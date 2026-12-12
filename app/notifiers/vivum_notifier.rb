# Every in-app notification (D299): its kind, a title and short body, and the app path it opens.
# Delivery to email and push is VIVUM's own (NotificationDelivery), not Noticed's.
class VivumNotifier < Noticed::Event
  notification_methods do
    def kind = event.params[:kind]
    def title = event.params[:title]
    def body = event.params[:body]
    def path = event.params[:path]
  end
end
