NAME_RULE = lambda do |value|
  ok = value.is_a?(String) && value.length.between?(3, 30)
  ok ? nil : "Ім'я повинно містити від 3 до 30 символів"
end

AGE_RULE = lambda do |value|
  ok = value.is_a?(Integer) && value.between?(18, 100)
  ok ? nil : "Вік повинен бути від 18 до 100"
end

EMAIL_RULE = lambda do |value|
  ok = value.is_a?(String) && value.match?(/\A[^@\s]+@[^@\s]+\.[^@\s]+\z/)
  ok ? nil : "Некоректний email"
end

PASSWORD_DIGIT_RULE = lambda do |value|
  value.to_s.match?(/\d/) ? nil : "Пароль повинен містити хоча б одну цифру"
end

PASSWORD_UPPER_RULE = lambda do |value|
  value.to_s.match?(/[A-Z]/) ? nil : "Пароль повинен містити хоча б одну велику літеру"
end

REQUIRED_RULE = lambda do |value|
  value.nil? || value.to_s.strip.empty? ? "Поле є обов'язковим" : nil
end

def create_min_length_validator(length)
  lambda do |value|
    value.to_s.length >= length ? nil : "Мінімальна довжина — #{length} символів"
  end
end

def validate(value, rules)
  rules.map { |rule| rule.call(value) }.compact
end

UNDER_21 = ->(user) { user[:age].is_a?(Integer) && user[:age] < 21 }

PARENT_EMAIL_RULES = Proc.new do |user|
  UNDER_21.call(user) ? [REQUIRED_RULE, EMAIL_RULE] : []
end

VALIDATORS = {
  name:         [NAME_RULE],
  age:          [AGE_RULE],
  email:        [EMAIL_RULE],
  password:     [create_min_length_validator(8), PASSWORD_DIGIT_RULE, PASSWORD_UPPER_RULE],
  parent_email: PARENT_EMAIL_RULES
}.freeze

def validate_user(user, validators)
  validators.each_with_object({}) do |(field, rules), result|
    rules = rules.call(user) if rules.respond_to?(:call)
    result[field] = validate(user[field], rules)
  end
end

def process_users(users)
  users.map { |user| yield(user) }
end

USERS = [
  { name: "Олена Коваль", age: 25, email: "olena@example.com", password: "Secret123" },
  { name: "Іван",         age: 17, email: "ivan-at-mail",      password: "short" },
  { name: "Марія Шевчук", age: 19, email: "maria@example.com", password: "Maria2024" },
  { name: "Петро Бондар", age: 20, email: "petro@example.com", password: "Petro2024",
    parent_email: "parent@example.com" },
  { name: "Ab",           age: "twenty", email: "",            password: "password" }
].each(&:freeze).freeze

puts "== Результати перевірки користувачів =="

reports = process_users(USERS) do |user|
  errors = validate_user(user, VALIDATORS)
  valid  = errors.values.all?(&:empty?)

  puts "\nКористувач: #{user[:name]} (#{valid ? 'OK' : 'є помилки'})"
  errors.each do |field, messages|
    if messages.empty?
      puts "  #{field}: []"
    else
      puts "  #{field}: #{messages.inspect}"
    end
  end

  valid
end

puts "\n== Підсумок =="
puts "Усього користувачів: #{reports.size}"
puts "Без помилок: #{reports.count(true)}"
puts "З помилками: #{reports.count(false)}"
