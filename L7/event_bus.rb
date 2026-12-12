class EventBus
  # Які лічильники показує stats: назва в звіті => тип запису в журналі
  STAT_KINDS = {
    published: :published, # опубліковано подій
    handled:   :success,   # успішних викликів обробників
    errors:    :error,     # помилок обробників
    rejected:  :rejected   # відхилених подій (фільтром або middleware)
  }.freeze

  def initialize
    @subscribers    = Hash.new { |hash, event| hash[event] = [] } # event => [[id, block], ...]
    @filters        = Hash.new { |hash, event| hash[event] = [] } # event => [lambda, ...]
    @middlewares    = []
    @error_handlers = []
    @last_id        = 0
    @journal        = [] # журнал для статистики
  end

  def self.create_rate_limiter(limit)
    count = 0
    lambda do |_payload|
      count += 1
      count <= limit
    end
  end

  def subscribe(event, &block)
    @last_id += 1
    @subscribers[event] << [@last_id, block]
    @last_id
  end

  def unsubscribe(event, id)
    before = @subscribers[event].size
    @subscribers[event].reject! { |subscriber_id, _| subscriber_id == id }
    @subscribers[event].size < before
  end

  def publish(event, payload)
    record(:published)
    delivered = false

    # Кінець ланцюга middleware: тут подія доходить до підписників
    final = lambda do |data|
      delivered = true
      dispatch(event, data)
    end

    build_chain(final).call(payload) if passes_filters?(event, payload)

    record(:rejected) unless delivered
    delivered
  end

  def use(middleware)
    @middlewares << middleware
  end

  def add_filter(event, predicate)
    @filters[event] << predicate
  end

  def on_error(&block)
    @error_handlers << block
  end

  def stats
    STAT_KINDS.transform_values { |kind| @journal.count(kind) }
  end

  private

  def record(kind)
    @journal << kind
  end

  # Усі фільтри мають повернути true
  def passes_filters?(event, payload)
    @filters[event].all? { |predicate| predicate.call(payload) }
  end

  # Збираємо ланцюг з кінця, щоб порядок middleware зберігся:
  # перший зареєстрований виконується першим
  def build_chain(final)
    @middlewares.reverse.inject(final) do |next_handler, middleware|
      ->(data) { middleware.call(data, next_handler) }
    end
  end

  # Виклик усіх обробників у порядку реєстрації.
  # Помилка одного обробника не зупиняє інших
  def dispatch(event, payload)
    @subscribers[event].dup.each do |id, handler|
      begin
        handler.call(payload)
        record(:success)
      rescue StandardError => e
        record(:error)
        notify_error(event, e, id)
      end
    end
  end

  def notify_error(event, error, subscriber_id)
    @error_handlers.each do |handler|
      begin
        handler.call(event, error, subscriber_id)
      rescue StandardError
        nil # збій обробника помилок не повинен ламати публікацію
      end
    end
  end
end

bus = EventBus.new

# Middleware (порядок виконання = порядок реєстрації)
logging = Proc.new do |payload, next_handler|
  puts "[middleware 1] отримано: #{payload}"
  next_handler.call(payload)
end

enrich = lambda do |payload, next_handler|
  puts "[middleware 2] додаємо поле processed"
  next_handler.call(payload.merge(processed: true)) # копія, оригінал не змінюється
end

blocker = lambda do |payload, next_handler|
  if payload[:blocked]
    puts "[middleware 3] подію заблоковано"
  else
    next_handler.call(payload)
  end
end

[logging, enrich, blocker].each { |middleware| bus.use(middleware) }

# Фільтри
bus.add_filter(:order_created, ->(payload) { payload[:amount] > 0 })
bus.add_filter(:order_created, EventBus.create_rate_limiter(4)) # не більше 4 публікацій

# Обробка помилок
bus.on_error do |event, error, subscriber_id|
  puts "  !! Помилка в події #{event}, підписник ##{subscriber_id}: #{error.message}"
end

# Підписники
logger_id = bus.subscribe(:order_created) { |data| puts "  [logger] замовлення ##{data[:id]}" }

bus.subscribe(:order_created) do |data|
  raise "не вдалося обробити замовлення ##{data[:id]}" if data[:id] == 2
  puts "  [risky] замовлення ##{data[:id]} оброблено"
end

mailer_id = bus.subscribe(:order_created) { |data| puts "  [mailer] лист для замовлення ##{data[:id]}" }

puts "== 1. Звичайна подія =="
bus.publish(:order_created, { id: 1, amount: 100 })

puts "\n== 2. Помилка одного підписника (інші працюють) =="
bus.publish(:order_created, { id: 2, amount: 200 })

puts "\n== 3. Фільтр відхиляє (amount <= 0) =="
bus.publish(:order_created, { id: 3, amount: -5 })

puts "\n== 4. Middleware зупиняє подію =="
bus.publish(:order_created, { id: 4, amount: 300, blocked: true })

puts "\n== 5. Відписка mailer =="
puts "Відписано: #{bus.unsubscribe(:order_created, mailer_id)}"
bus.publish(:order_created, { id: 5, amount: 400 })

puts "\n== 6. Rate limiter (ліміт вичерпано) =="
bus.publish(:order_created, { id: 6, amount: 500 })

puts "\n== Статистика =="
bus.stats.each { |name, value| puts "#{name}: #{value}" }
