require_relative "inventory"

path = File.join(__dir__, "data", "products.json")

begin
  products = Inventory.load(path)
  kopecks = Inventory.total(products)
  puts format("%d.%02d грн", kopecks / 100, kopecks % 100)
rescue Inventory::ReadError => e
  warn "Помилка читання: #{e.message}"
  exit 3
rescue Inventory::DataError => e
  warn "Помилка даних: #{e.message}"
  exit 2
end
