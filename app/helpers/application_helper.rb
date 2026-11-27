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

  def format_compact_creds(amount)
    value = amount.to_i
    return value.to_s if value < 1_000

    step, suffix = if value >= 1_000_000_000
      [ 100_000_000, "B" ]
    elsif value >= 1_000_000
      [ 100_000, "M" ]
    else
      [ 100, "k" ]
    end

    whole, tenths = (value / step).divmod(10)
    "#{number_with_delimiter(whole)}.#{tenths}#{suffix}"
  end

  def format_exact_creds(amount)
    number_with_delimiter(amount.to_i)
  end
end
