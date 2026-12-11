# Paste-to-claims (LS02, D277–D284): the host pastes comments copied from the WhatsApp group,
# reviews the rows, and one Confirm makes the ticked claims. The pasted text is only read for
# the review page; it isn't stored or logged.
class Sell::SaleSessions::ClaimPastesController < Sell::BaseController
  include SaleSessionScoped
  requires_capability "sales.quick_claim"
  requires_capability "sales.paste_claims"
  before_action { authorize! @sale_session, to: :host? }
  before_action :require_live

  def new
  end

  def create
    @claim_items = @sale_session.claim_items.active.includes(:stock_item)
    @rows = SaleSession::PastedClaims.new(@sale_session).rows(params[:pasted])
    if @rows.empty?
      flash.now[:alert] = "No claims found. Copy the messages from the group with their time and name."
      render :new, status: :unprocessable_entity
    else
      render :review
    end
  end

  def confirm
    rows = params.fetch(:rows, {}).values.map { it.permit(:tick, :sent_at, :sender, :claim_item_id, :quantity, :holder_choice) }
    result = SaleSession::PastedClaims.new(@sale_session).confirm!(rows, member: Current.user, waitlist: capability?("sales.waitlist"))
    redirect_to sell_sale_session_host_path(@sale_session), notice: summary(result), alert: result.refused.to_sentence.presence
  end

  private
    def require_live
      back(alert: "Paste comments while the session is live.") unless @sale_session.live?
    end

    def summary(result)
      held, waiting = result.claims.partition(&:held?)
      parts = [ "#{held.size} held", ("#{waiting.size} on the waitlist" if waiting.any?), ("#{result.skipped.size} already claimed" if result.skipped.any?) ]
      "Pasted claims: #{parts.compact.join(', ')}."
    end
end
