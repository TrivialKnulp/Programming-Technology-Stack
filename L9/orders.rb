ORDERS = [
  { id: 1, customer: "Олена", amount: 1500, status: "paid",      category: "electronics" },
  { id: 2, customer: "Іван",  amount: 300,  status: "pending",   category: "books" },
  { id: 3, customer: "Марія", amount: 800,  status: "paid",      category: "clothing" },
  { id: 4, customer: "Петро", amount: 1200, status: "cancelled", category: "books" },
  { id: 5, customer: "Анна",  amount: 500,  status: "paid",      category: "books" }
].each(&:freeze).freeze

def filter_orders(orders)
  orders.select { |order| yield(order) }
end

# Кожна лямбда приймає замовлення і повертає розмір знижки (0 — якщо не підходить)
DISCOUNT_OVER_1000   = ->(order) { order[:amount] > 1000 ? 0.10 : 0 }
DISCOUNT_BOOKS       = ->(order) { order[:category] == "books" ? 0.05 : 0 }
DISCOUNT_ELECTRONICS = ->(order) { order[:category] == "electronics" ? 0.15 : 0 }

def apply_discount(order, rule)
  discount = rule.call(order)
  order.merge(amount: (order[:amount] * (1 - discount)).round(2))
end

def process_orders(orders, operation)
  orders.each { |order| operation.call(order) }
end

PRINT_ORDER = Proc.new do |order|
  puts "##{order[:id]} #{order[:customer]} | #{order[:category]} | #{order[:amount]} грн | #{order[:status]}"
end

DESCRIBE_ORDER = Proc.new do |order|
  puts "Замовлення №#{order[:id]} від #{order[:customer]} на суму #{order[:amount]} грн (#{order[:status]})"
end

def calculate_stats(orders)
  paid         = orders.select { |o| o[:status] == "paid" }
  paid_amounts = paid.map { |o| o[:amount] }
  total        = paid_amounts.reduce(0) { |sum, amount| sum + amount }
  average      = paid.empty? ? 0 : (total / paid.size.to_f).round(2)

  {
    "Усього замовлень"      => orders.size,
    "Оплачених замовлень"   => paid.size,
    "Загальна вартість"     => total,
    "Середня вартість"      => average
  }
end

puts "== Усі замовлення (Proc: PRINT_ORDER) =="
process_orders(ORDERS, PRINT_ORDER)

puts "\n== Опис замовлень (Proc: DESCRIBE_ORDER) =="
process_orders(ORDERS, DESCRIBE_ORDER)

puts "\n== Фільтр: оплачені =="
process_orders(filter_orders(ORDERS) { |o| o[:status] == "paid" }, PRINT_ORDER)

puts "\n== Фільтр: книги дорожче 250 грн =="
process_orders(filter_orders(ORDERS) { |o| o[:category] == "books" && o[:amount] > 250 }, PRINT_ORDER)

puts "\n== Знижки =="
[
  [ORDERS[3], DISCOUNT_OVER_1000,   "10% для замовлень понад 1000"],
  [ORDERS[1], DISCOUNT_BOOKS,       "5% для книг"],
  [ORDERS[0], DISCOUNT_ELECTRONICS, "15% для електроніки"]
].each do |order, rule, title|
  new_order = apply_discount(order, rule)
  puts "#{title}: замовлення ##{order[:id]} було #{order[:amount]}, стало #{new_order[:amount]}"
end

puts "\nОригінал не змінився: #{ORDERS[0][:amount]}"

puts "\n== Статистика =="
calculate_stats(ORDERS).each { |name, value| puts "#{name}: #{value}" }
