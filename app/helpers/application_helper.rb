module ApplicationHelper
  def save_icon_button(title: "Save")
    tag.button(
      type: "submit",
      title: title,
      aria: { label: title },
      class: "inline-flex h-6 w-6 shrink-0 cursor-pointer items-center justify-center rounded bg-emerald-600 text-white transition hover:bg-emerald-500"
    ) do
      tag.svg(class: "h-3.5 w-3.5", viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
        tag.path(
          "fill-rule": "evenodd",
          "clip-rule": "evenodd",
          d: "M16.704 4.153a.75.75 0 01.143 1.052l-8 10.5a.75.75 0 01-1.127.075l-4.5-4.5a.75.75 0 011.06-1.06l3.894 3.893 7.48-9.817a.75.75 0 011.05-.143z"
        )
      end
    end
  end

  def cancel_icon_button(action:, title: "Cancel")
    tag.button(
      type: "button",
      title: title,
      aria: { label: title },
      data: { action: action },
      class: "inline-flex h-6 w-6 shrink-0 cursor-pointer items-center justify-center rounded bg-rose-600 text-white transition hover:bg-rose-500"
    ) do
      tag.svg(class: "h-3.5 w-3.5", viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
        tag.path(
          d: "M6.28 5.22a.75.75 0 00-1.06 1.06L8.94 10l-3.72 3.72a.75.75 0 101.06 1.06L10 11.06l3.72 3.72a.75.75 0 101.06-1.06L11.06 10l3.72-3.72a.75.75 0 00-1.06-1.06L10 8.94 6.28 5.22z"
        )
      end
    end
  end

  def die_icon(classes: "h-3 w-3")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M5 2h10a3 3 0 013 3v10a3 3 0 01-3 3H5a3 3 0 01-3-3V5a3 3 0 013-3zm1.5 3.1a1.4 1.4 0 100 2.8 1.4 1.4 0 000-2.8zm7 0a1.4 1.4 0 100 2.8 1.4 1.4 0 000-2.8zM10 8.6a1.4 1.4 0 100 2.8 1.4 1.4 0 000-2.8zm-3.5 3.5a1.4 1.4 0 100 2.8 1.4 1.4 0 000-2.8zm7 0a1.4 1.4 0 100 2.8 1.4 1.4 0 000-2.8z"
      )
    end
  end

  def move_icon(classes: "h-3.5 w-3.5")
    tag.svg(
      class: classes,
      viewBox: "0 0 20 20",
      fill: "none",
      stroke: "currentColor",
      "stroke-width": "1.75",
      "stroke-linecap": "round",
      "stroke-linejoin": "round",
      aria: { hidden: true }
    ) do
      tag.path(
        d: "M10 2.5v15M2.5 10h15M7.5 5L10 2.5 12.5 5M7.5 15L10 17.5 12.5 15M5 7.5L2.5 10 5 12.5M15 7.5L17.5 10 15 12.5"
      )
    end
  end
end
