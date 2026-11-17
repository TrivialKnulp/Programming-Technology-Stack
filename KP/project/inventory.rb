require "json"

module Inventory
  class Error < StandardError; end
  class ReadError < Error; end
  class DataError < Error; end

  def self.load(path)
    text = File.read(path, encoding: "UTF-8")
    data = JSON.parse(text)

    raise DataError, "Корінь має бути масивом" unless data.is_a?(Array)

    data.each_with_index do |product, index|
      validate(product, index + 1)
    end

    data
  rescue Errno::ENOENT
    raise ReadError, "Файл не знайдено: #{path}"
  rescue JSON::ParserError => e
    raise DataError, "Некоректний JSON: #{e.message}"
  end

  def self.total(products)
    products.sum { |p| p["price_in_kopecks"] * p["quantity"] }
  end

  def self.validate(product, number)
    raise DataError, "Запис #{number}: має бути об'єктом" unless product.is_a?(Hash)

    name = product["name"]
    unless name.is_a?(String) && !name.strip.empty?
      raise DataError, "Запис #{number}: name має бути непорожнім рядком"
    end

    ["price_in_kopecks", "quantity"].each do |field|
      value = product[field]
      unless value.is_a?(Integer) && value >= 0
        raise DataError, "Запис #{number}: #{field} має бути невід'ємним цілим числом"
      end
    end
  end
end
