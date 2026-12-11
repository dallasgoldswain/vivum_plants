# Paste-to-claims (LS02, D277–D284): messages copied from the WhatsApp group become rows the
# host reviews before anything is claimed. A stock code or claim item number picks the item
# (D279); the sender's phone matches a buyer and their name an alias in the session's group,
# and anyone else becomes a new alias on Confirm (D281). Each claim keeps its message's time
# and sender as its reference, so a message pasted again is skipped (D283). The pasted text
# is never stored.
class SaleSession::PastedClaims
  MAX_LENGTH = 50_000
  MAX_ROWS = 200
  MAX_QUANTITY = 99

  Message = Data.define(:sent_at, :sender, :text)
  Row = Data.define(:sent_at, :sender, :text, :claim_item, :quantity, :holder_choice, :holder_label, :claimed) do
    def ticked? = claim_item.present? && !claimed && !text.include?("?")
    def reference = SaleSession::PastedClaims.reference(sent_at, sender)
  end
  Result = Data.define(:claims, :skipped, :refused)

  # iPhone: "[2026/12/11, 10:02:15] Sam: S-0012 mine"; Android: "[10:02, 11/12/2026] Sam: mine";
  # older Android copies: "11/12/2026, 10:02 - Sam: mine".
  BRACKETED = /\A\[(?<stamp>[^\]]+)\]\s*(?<sender>[^:]+?):\s?(?<text>.*)\z/
  DASHED = %r{\A(?<stamp>\d{1,4}[/.\-]\d{1,2}[/.\-]\d{1,4},?\s+\d{1,2}:\d{2}(?::\d{2})?(?:\s?[ap]\.?\s?m\.?)?)\s+-\s+(?<sender>[^:]+?):\s?(?<text>.*)\z}i
  INVISIBLE = /[‎‏‪-‮⁦-⁩﻿]/
  CLAIM_WORD = /\b(mine|claim(ed)?)\b/i

  def self.reference(sent_at, sender) = "#{sent_at.strftime(sent_at.sec.zero? ? '%-d %b %Y %H:%M' : '%-d %b %Y %H:%M:%S')} · #{sender}".truncate(120)

  def self.parse(text)
    messages = []
    text.to_s.first(MAX_LENGTH).gsub(INVISIBLE, "").tr("  ", "  ").each_line(chomp: true) do |line|
      header = line.strip.match(BRACKETED) || line.strip.match(DASHED)
      sent_at = header && parse_stamp(header[:stamp])
      if sent_at
        messages << Message.new(sent_at: sent_at, sender: header[:sender].squish.first(120), text: header[:text].strip)
      elsif messages.any? && line.present?
        last = messages.pop
        messages << last.with(text: "#{last.text}\n#{line.strip}")
      end
    end
    messages
  end

  # "2026/12/11, 10:02:15", "10:02, 11/12/2026", "11/12/26, 9:05 pm": dates are day first
  # unless they start with the year.
  def self.parse_stamp(stamp)
    time, date = stamp.split(/,\s*/, 2).partition { it.include?(":") }.map(&:first)
    return unless time && date

    hour, minute, second, meridiem = time.match(/\A\s*(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([ap])?/i)&.captures
    numbers = date.scan(/\d+/).map(&:to_i)
    return unless hour && numbers.size == 3

    year, month, day = numbers.first > 31 ? numbers : numbers.reverse
    day, month = month, day if month > 12
    year += 2000 if year < 100
    hour = hour.to_i % 12 + (meridiem.to_s.casecmp?("p") ? 12 : 0) if meridiem
    Time.zone.local(year, month, day, hour.to_i, minute.to_i, second.to_i)
  rescue ArgumentError
    nil
  end

  attr_reader :session

  def initialize(session)
    @session = session
  end

  # One row per item a claim message names, or one row to choose the item for a bare "mine".
  # Other chat is left out. Rows are in message time order (D280).
  def rows(text)
    messages = self.class.parse(text).each_with_index.sort_by { |message, index| [ message.sent_at, index ] }.map(&:first)
    messages.flat_map { rows_for(it) }.uniq { [ it.reference, it.claim_item&.id ] }.first(MAX_ROWS)
  end

  # Claims the ticked rows oldest message first (D280); a refused row doesn't stop the rest.
  def confirm!(entries, member:, waitlist:)
    claims, skipped, refused = [], [], []
    entries.filter_map { entry(it) }.each_with_index.sort_by { |row, index| [ row.first, index ] }.map(&:first).each do |sent_at, sender, claim_item, quantity, choice|
      reference = self.class.reference(sent_at, sender)
      next skipped << sender if claimed?(reference, claim_item)

      holder = session.holder(choice, sender, member: member)
      claims << claim_item.claim!(member: member, holder: holder, quantity: quantity, message_reference: reference, waitlist: waitlist, pasted: true)
    rescue SaleSession::Refused, Stock::Ledger::Refused => error
      refused << "#{sender}: #{error.message}"
    end
    Result.new(claims:, skipped:, refused:)
  end

  private
    def claim_items = @claim_items ||= session.claim_items.active.includes(:stock_item).to_a

    def rows_for(message)
      matches = item_matches(message.text)
      return [] if matches.empty? && !message.text.match?(CLAIM_WORD)

      choice, label = holder_for(message.sender)
      (matches.presence || [ [ nil, 1 ] ]).map do |claim_item, quantity|
        Row.new(sent_at: message.sent_at, sender: message.sender, text: message.text, claim_item: claim_item, quantity: quantity,
                holder_choice: choice, holder_label: label, claimed: claim_item.present? && claimed?(self.class.reference(message.sent_at, message.sender), claim_item))
      end
    end

    # "S-0012", "#3", "2 x S-0012", "#3 x2".
    def item_matches(text)
      claim_items.filter_map do |claim_item|
        tokens = [ Regexp.escape(claim_item.label) ]
        tokens << Regexp.escape(claim_item.stock_item.code) if claim_item.stock_item.code.present?
        match = text.match(/(?<![\w\-#])(?:(\d+)\s*[x×]\s*)?(?:#{tokens.join('|')})(?![\w\-])(?:\s*[x×]\s*(\d+))?/i)
        next unless match

        quantity = (match[1] || match[2] || 1).to_i.clamp(1, MAX_QUANTITY)
        [ claim_item, claim_item.stock_item.specimen? ? 1 : quantity ]
      end
    end

    def holder_for(sender)
      phone = PhoneNumber.normalise(sender)
      if PhoneNumber.valid?(phone) && (buyer = session.seller.buyers.active.find_by(phone: phone))
        [ "buyer:#{buyer.id}", buyer.name ]
      elsif (existing = session.seller.buyer_aliases.where("LOWER(name) = ?", sender.downcase).find_by(group_name: session.channel))
        [ "alias:#{existing.id}", existing.label ]
      else
        [ "", "New alias: #{sender}" ]
      end
    end

    def claimed?(reference, claim_item) = claim_item.claims.exists?(message_reference: reference)

    # A submitted row: only ticked rows with an item of this session count.
    def entry(params)
      return unless params[:tick] == "1" && params[:claim_item_id].present?

      sent_at = Time.zone.iso8601(params[:sent_at].to_s)
      sender = params[:sender].to_s.squish.first(120)
      return if sender.empty?

      claim_item = session.claim_items.find(params[:claim_item_id])
      [ sent_at, sender, claim_item, params[:quantity].to_i.clamp(1, MAX_QUANTITY), params[:holder_choice].to_s ]
    rescue ArgumentError
      nil
    end
end
