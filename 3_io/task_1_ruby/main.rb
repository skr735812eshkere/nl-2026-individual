require 'csv'
require 'date'

abort 'Usage: ruby main.rb instruments.csv report.csv' unless ARGV.length == 2
print 'Check date (YYYY-MM-DD): '
date = Date.iso8601(STDIN.readline.strip)
overdue = []
CSV.foreach(ARGV[0], headers: true) do |row|
  last = Date.iso8601(row.fetch('last_check'))
  interval = Integer(row.fetch('interval_days'), 10)
  raise 'Interval must be positive' unless interval.positive?
  due = last + interval
  days = (date - due).to_i
  overdue << [row.fetch('id'), row.fetch('name'), due.iso8601, days] if days.positive?
end
headers = %w[id name due_date overdue_days]
CSV.open(ARGV[1], 'w', write_headers: true, headers: headers) do |csv|
  overdue.each { |row| csv << row }
end
overdue.each { |id, name, due, days| puts "#{id} | #{name} | #{due} | #{days} days" }
puts "Overdue instruments: #{overdue.length}"
