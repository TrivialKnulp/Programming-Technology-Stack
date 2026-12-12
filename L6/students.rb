require 'csv'

FILE   = 'students.csv'
REPORT = 'report.txt'

# ---------- Введення та валідація ----------

def ask(text)
  print text
  line = gets
  exit if line.nil? # Ctrl+D / кінець введення
  line.strip
end

def valid_grade?(str)
  str.to_s.match?(/\A\d+\z/) && str.to_i.between?(0, 100)
end

def ask_grade(text)
  loop do
    value = ask(text)
    return value.to_i if valid_grade?(value)
    puts 'Помилка: оцінка має бути цілим числом від 0 до 100.'
  end
end

def ask_text(text)
  loop do
    value = ask(text)
    return value unless value.empty?
    puts 'Помилка: поле не може бути порожнім.'
  end
end

# ---------- Робота з CSV ----------

def load_data
  unless File.exist?(FILE)
    puts "Файл #{FILE} не знайдено. Створено новий порожній файл."
    save_data([])
    return []
  end

  records = []
  begin
    CSV.foreach(FILE, headers: true).with_index(2) do |row, line|
      name    = row['name'].to_s.strip
      subject = row['subject'].to_s.strip
      grade   = row['grade'].to_s.strip

      if name.empty? || subject.empty? || !valid_grade?(grade)
        puts "Рядок #{line} пропущено (некоректні дані): #{row.to_h}"
        next
      end
      records << { name: name, subject: subject, grade: grade.to_i }
    end
  rescue CSV::MalformedCSVError => e
    puts "Помилка формату CSV: #{e.message}"
  rescue SystemCallError => e
    puts "Не вдалося прочитати файл: #{e.message}"
  end

  puts 'Файл порожній або не містить коректних даних.' if records.empty?
  records
end

def save_data(records)
  CSV.open(FILE, 'w') do |csv|
    csv << %w[name subject grade]
    records.each { |r| csv << [r[:name], r[:subject], r[:grade]] }
  end
  true
rescue SystemCallError => e
  puts "Не вдалося зберегти файл: #{e.message}"
  false
end

# ---------- Розрахунки ----------

def average(numbers)
  (numbers.sum.to_f / numbers.size).round(2)
end

def student_averages(records)
  records.group_by { |r| r[:name] }
         .transform_values { |list| average(list.map { |r| r[:grade] }) }
end

def subject_averages(records)
  records.group_by { |r| r[:subject] }
         .transform_values { |list| average(list.map { |r| r[:grade] }) }
end

def best_and_worst(records)
  avgs = student_averages(records)
  best  = avgs.values.max
  worst = avgs.values.min
  [avgs.select { |_, v| v == best }, avgs.select { |_, v| v == worst }]
end

# ---------- Виведення ----------

def print_records(records)
  if records.empty?
    puts 'Даних немає.'
    return
  end
  records.each_with_index do |r, i|
    puts format('%2d. %-12s %-12s %3d', i + 1, r[:name], r[:subject], r[:grade])
  end
end

def print_averages(records)
  return puts('Даних немає.') if records.empty?
  student_averages(records).each { |name, avg| puts "#{name}: #{avg}" }
end

def print_best_worst(records)
  return puts('Даних немає.') if records.empty?
  best, worst = best_and_worst(records)
  puts 'Найвищий середній бал: ' + best.map { |n, v| "#{n} (#{v})" }.join(', ')
  puts 'Найнижчий середній бал: ' + worst.map { |n, v| "#{n} (#{v})" }.join(', ')
end

def print_subjects(records)
  return puts('Даних немає.') if records.empty?
  subject_averages(records).each { |subj, avg| puts "#{subj}: #{avg}" }
end

def find_student(records)
  name = ask_text("Ім'я студента: ")
  found = records.select { |r| r[:name].casecmp?(name) }
  if found.empty?
    puts 'Студента не знайдено.'
  else
    found.each { |r| puts "#{r[:subject]}: #{r[:grade]}" }
    puts "Середній бал: #{average(found.map { |r| r[:grade] })}"
  end
end

# ---------- Звіт ----------

def build_report(records)
  lines = []
  lines << 'СТАТИСТИЧНИЙ ЗВІТ'
  lines << "Дата: #{Time.now.strftime('%Y-%m-%d %H:%M')}"
  lines << "Всього оцінок: #{records.size}"
  lines << ''
  lines << 'Середній бал студентів:'
  student_averages(records).each { |n, v| lines << "  #{n}: #{v}" }
  lines << ''
  best, worst = best_and_worst(records)
  lines << 'Найкращий: ' + best.map { |n, v| "#{n} (#{v})" }.join(', ')
  lines << 'Найгірший: ' + worst.map { |n, v| "#{n} (#{v})" }.join(', ')
  lines << ''
  lines << 'Середній бал за предметами:'
  subject_averages(records).each { |s, v| lines << "  #{s}: #{v}" }
  lines.join("\n")
end

def save_report(records)
  return puts('Немає даних для звіту.') if records.empty?
  File.write(REPORT, build_report(records))
  puts "Звіт збережено у #{REPORT}"
rescue SystemCallError => e
  puts "Не вдалося записати звіт: #{e.message}"
end

# ---------- Додавання / редагування / видалення ----------

def add_grade(records)
  name    = ask_text("Ім'я: ")
  subject = ask_text('Предмет: ')
  grade   = ask_grade('Оцінка (0-100): ')
  records << { name: name, subject: subject, grade: grade }
  save_data(records)
  puts 'Оцінку додано.'
end

def ask_index(records)
  print_records(records)
  return nil if records.empty?
  num = ask('Номер запису (Enter - скасувати): ')
  return nil if num.empty?
  idx = num.to_i - 1
  if num.match?(/\A\d+\z/) && idx.between?(0, records.size - 1)
    idx
  else
    puts 'Невірний номер.'
    nil
  end
end

def edit_grade(records)
  idx = ask_index(records)
  return if idx.nil?
  records[idx][:grade] = ask_grade('Нова оцінка (0-100): ')
  save_data(records)
  puts 'Оцінку змінено.'
end

def delete_grade(records)
  idx = ask_index(records)
  return if idx.nil?
  removed = records.delete_at(idx)
  save_data(records)
  puts "Видалено: #{removed[:name]} / #{removed[:subject]} / #{removed[:grade]}"
end

# ---------- Меню ----------

def show_menu
  puts <<~MENU

    ===== Успішність студентів =====
    1. Показати всі оцінки
    2. Середній бал студентів
    3. Найкращий і найгірший студент
    4. Середній бал за предметами
    5. Пошук студента за ім'ям
    6. Зберегти звіт у report.txt
    7. Додати оцінку
    8. Змінити оцінку
    9. Видалити оцінку
    0. Вихід
  MENU
end

def main
  records = load_data
  loop do
    show_menu
    case ask('Вибір: ')
    when '1' then print_records(records)
    when '2' then print_averages(records)
    when '3' then print_best_worst(records)
    when '4' then print_subjects(records)
    when '5' then find_student(records)
    when '6' then save_report(records)
    when '7' then add_grade(records)
    when '8' then edit_grade(records)
    when '9' then delete_grade(records)
    when '0' then break
    else puts 'Невірний пункт меню.'
    end
  end
  puts 'До побачення!'
end

main