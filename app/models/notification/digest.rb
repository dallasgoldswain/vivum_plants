# One user's daily digest for a date (NT04, D296): open care tasks due that day or overdue, by
# plant and task name, and the seller notifications of the last day they haven't read. No
# notes, ever. Empty means no email.
class Notification::Digest
  attr_reader :user, :date

  def initialize(user, date)
    @user, @date = user, date
  end

  def care_tasks
    return [] unless user.notify?("care_due", "email") && Capabilities.enabled?("care.reminders", user: user)

    @care_tasks ||= user.care_tasks.visible_on(date).where(due_on: ..date).includes(:plant, :environment, :care_schedule).order(:due_on, :id).to_a
  end

  def notifications
    @notifications ||= user.notifications.unread.where(created_at: 1.day.ago..).includes(:event).order(created_at: :desc).to_a
      .select { it.kind != "care_due" && user.notify?(it.kind, "email") }
  end

  def empty? = care_tasks.empty? && notifications.empty?
  def overdue = care_tasks.count { it.due_on < date }
end
