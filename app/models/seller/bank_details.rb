# The bank account buyers pay into by EFT (D247, D260), shown on the buyer link while an
# order isn't paid in full. The account number is encrypted at rest.
module Seller::BankDetails
  extend ActiveSupport::Concern

  ACCOUNT_TYPES = { "cheque" => "Cheque / current", "savings" => "Savings", "transmission" => "Transmission", "business" => "Business" }.freeze
  FIELDS = %w[ bank_name bank_account_holder bank_account_number bank_branch_code bank_account_type ].freeze

  included do
    encrypts :bank_account_number

    normalizes :bank_name, :bank_account_holder, with: ->(value) { value.squish.presence }
    normalizes :bank_account_number, :bank_branch_code, with: ->(value) { value.gsub(/[\s-]/, "").presence }
    normalizes :bank_account_type, with: ->(value) { value.presence }

    validates :bank_name, length: { maximum: 60 }
    validates :bank_account_holder, length: { maximum: 120 }
    validates :bank_account_number, format: { with: /\A\d{5,16}\z/, message: "must be 5 to 16 digits" }, allow_nil: true
    validates :bank_branch_code, format: { with: /\A\d{6}\z/, message: "must be 6 digits" }, allow_nil: true
    validates :bank_account_type, inclusion: { in: ACCOUNT_TYPES.keys }, allow_nil: true
    validates :bank_name, :bank_account_number, presence: { message: "is needed with the other bank details" }, if: -> { FIELDS.any? { self[it].present? } }
  end

  def bank_details? = bank_name.present? && bank_account_number.present?
end
