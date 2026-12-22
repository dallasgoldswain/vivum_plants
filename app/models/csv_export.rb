require "csv"

# CSV downloads that are safe to open in a spreadsheet. Names and notes can come from outside
# the business (the public request form), and a cell starting with =, +, - or @ would run as a
# formula, so those get a leading apostrophe. Numbers and phone numbers stay as they are.
class CsvExport
  FORMULA = /\A[=+\-@\t\r]/
  NUMBER = /\A[+-]?\d+([.,]\d+)?\z/

  def self.generate
    CSV.generate { |csv| yield new(csv) }
  end

  def self.safe(value)
    return value unless value.is_a?(String) && value.match?(FORMULA) && !value.match?(NUMBER)

    "'#{value}"
  end

  def initialize(csv)
    @csv = csv
  end

  def <<(row)
    @csv << row.map { self.class.safe(it) }
    self
  end
end
