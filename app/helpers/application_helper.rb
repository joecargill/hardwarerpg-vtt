module ApplicationHelper
  def cancel_icon_button(action:, title: "Cancel")
    tag.button(
      type: "button",
      title: title,
      aria: { label: title },
      data: { action: action },
      class: "btn btn-danger h-10 w-10 sm:h-6 sm:w-6 shrink-0 p-0"
    ) do
      close_icon(classes: "h-4 w-4 sm:h-3.5 sm:w-3.5")
    end
  end
end
