# Errors seen in production (D312): read-only for operators.
class ErrorEventResource < Madmin::Resource
  attribute :id, form: false
  attribute :error_class, index: true
  attribute :message, index: true
  attribute :location, index: true
  attribute :occurrences, index: true
  attribute :last_seen_at, index: true
  attribute :first_seen_at, index: false
  attribute :source, index: false
  attribute :context, index: false
  attribute :backtrace, index: false
  attribute :notified_at, index: false

  def self.readonly? = true
  def self.default_sort_column = "last_seen_at"
  def self.default_sort_direction = "desc"
  def self.display_name(record) = "#{record.error_class} · #{record.location}"
end
