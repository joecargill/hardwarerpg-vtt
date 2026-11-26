module IconHelper
  def eye_icon(classes: "h-5 w-5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(d: "M10 12.5a2.5 2.5 0 100-5 2.5 2.5 0 000 5z") +
        tag.path(
          "fill-rule": "evenodd",
          "clip-rule": "evenodd",
          d: "M.664 10.59a1.651 1.651 0 010-1.186A10.004 10.004 0 0110 3c4.257 0 7.893 2.66 9.336 6.41.147.381.146.804 0 1.186A10.004 10.004 0 0110 17c-4.257 0-7.893-2.66-9.336-6.41zM14 10a4 4 0 11-8 0 4 4 0 018 0z"
        )
    end
  end

  def trash_icon(classes: "h-5 w-5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M8.75 1A2.75 2.75 0 006 3.75v.443c-.795.077-1.584.176-2.365.298a.75.75 0 10.23 1.482l.149-.022.841 10.518A2.75 2.75 0 007.596 19h4.807a2.75 2.75 0 002.742-2.53l.841-10.52.149.023a.75.75 0 00.23-1.482A41.03 41.03 0 0014 4.193V3.75A2.75 2.75 0 0011.25 1h-2.5zM10 4c.84 0 1.673.025 2.5.075V3.75c0-.69-.56-1.25-1.25-1.25h-2.5c-.69 0-1.25.56-1.25 1.25v.325C8.327 4.025 9.16 4 10 4zM8.58 7.72a.75.75 0 00-1.5.06l.3 7.5a.75.75 0 101.5-.06l-.3-7.5zm4.34.06a.75.75 0 10-1.5-.06l-.3 7.5a.75.75 0 101.5.06l.3-7.5z"
      )
    end
  end

  def edit_icon(classes: "h-5 w-5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        d: "M2.695 14.763l-1.262 3.154a.5.5 0 00.65.65l3.155-1.262a4 4 0 001.343-.885L17.5 5.5a2.121 2.121 0 00-3-3L3.58 13.42a4 4 0 00-.885 1.343z"
      )
    end
  end

  def move_icon(classes: "h-5 w-5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M13.2 2.24a.75.75 0 00.04 1.06l2.1 1.95H6.75a.75.75 0 000 1.5h8.59l-2.1 1.95a.75.75 0 101.02 1.1l3.5-3.25a.75.75 0 000-1.1l-3.5-3.25a.75.75 0 00-1.06.04zm-6.4 8a.75.75 0 00-1.06-.04l-3.5 3.25a.75.75 0 000 1.1l3.5 3.25a.75.75 0 101.02-1.1l-2.1-1.95h8.59a.75.75 0 000-1.5H4.66l2.1-1.95a.75.75 0 00.04-1.06z"
      )
    end
  end

  def restore_icon(classes: "h-5 w-5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M7.79 4.21a.75.75 0 010 1.06L5.56 7.5h6.69a4.75 4.75 0 010 9.5H10a.75.75 0 010-1.5h2.25a3.25 3.25 0 000-6.5H5.56l2.23 2.23a.75.75 0 11-1.06 1.06l-3.5-3.5a.75.75 0 010-1.06l3.5-3.5a.75.75 0 011.06 0z"
      )
    end
  end

  def close_icon(classes: "h-5 w-5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        d: "M6.28 5.22a.75.75 0 00-1.06 1.06L8.94 10l-3.72 3.72a.75.75 0 101.06 1.06L10 11.06l3.72 3.72a.75.75 0 101.06-1.06L11.06 10l3.72-3.72a.75.75 0 00-1.06-1.06L10 8.94 6.28 5.22z"
      )
    end
  end

  def arrow_left_icon(classes: "h-5 w-5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M17 10a.75.75 0 01-.75.75H5.612l4.158 3.96a.75.75 0 11-1.04 1.08l-5.5-5.25a.75.75 0 010-1.08l5.5-5.25a.75.75 0 111.04 1.08L5.612 9.25H16.25A.75.75 0 0117 10z"
      )
    end
  end

  def shield_icon(classes: "h-3.5 w-3.5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M9.661 2.237a.531.531 0 01.678 0 11.947 11.947 0 007.078 2.749.5.5 0 01.479.425c.069.52.104 1.05.104 1.59 0 5.162-3.26 9.563-7.834 11.256a.48.48 0 01-.332 0C5.26 16.564 2 12.163 2 7c0-.538.035-1.069.104-1.589a.5.5 0 01.48-.425 11.947 11.947 0 007.077-2.75z"
      )
    end
  end

  def buffer_icon(classes: "h-3.5 w-3.5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(d: "M14 6H6v8h8V6z") +
        tag.path(
          "fill-rule": "evenodd",
          "clip-rule": "evenodd",
          d: "M9.25 3V1.75a.75.75 0 011.5 0V3h1.5V1.75a.75.75 0 011.5 0V3h.5A2.75 2.75 0 0117 5.75v.5h1.25a.75.75 0 010 1.5H17v1.5h1.25a.75.75 0 010 1.5H17v1.5h1.25a.75.75 0 010 1.5H17v.5A2.75 2.75 0 0114.25 17h-.5v1.25a.75.75 0 01-1.5 0V17h-1.5v1.25a.75.75 0 01-1.5 0V17h-1.5v1.25a.75.75 0 01-1.5 0V17h-.5A2.75 2.75 0 013 14.25v-.5H1.75a.75.75 0 010-1.5H3v-1.5H1.75a.75.75 0 010-1.5H3v-1.5H1.75a.75.75 0 010-1.5H3v-.5A2.75 2.75 0 015.75 3h.5V1.75a.75.75 0 011.5 0V3h1.5zM4.5 5.75c0-.69.56-1.25 1.25-1.25h8.5c.69 0 1.25.56 1.25 1.25v8.5c0 .69-.56 1.25-1.25 1.25h-8.5c-.69 0-1.25-.56-1.25-1.25v-8.5z"
        )
    end
  end

  def weapon_icon(classes: "h-3 w-3")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        d: "M18 2L13.8 2.8L7.5 9.1L5.8 7.4A1.15 1.15 0 0 0 4.2 9L6.8 11.6L3.8 14.6A2 2 0 1 0 5.4 16.2L8.4 13.2L11 15.8A1.15 1.15 0 0 0 12.6 14.2L10.9 12.5L17.2 6.2Z"
      )
    end
  end

  def hack_icon(classes: "h-3 w-3")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M3.25 3A2.25 2.25 0 001 5.25v9.5A2.25 2.25 0 003.25 17h13.5A2.25 2.25 0 0019 14.75v-9.5A2.25 2.25 0 0016.75 3H3.25zm.943 8.752a.75.75 0 01.055-1.06L6.128 9 4.248 7.308a.75.75 0 111.004-1.116l2.5 2.25a.75.75 0 010 1.116l-2.5 2.25a.75.75 0 01-1.06-.056zM9.75 10.5a.75.75 0 000 1.5h4.5a.75.75 0 000-1.5h-4.5z"
      )
    end
  end

  def cyberware_icon(classes: "h-3 w-3")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M7.84 1.804A1 1 0 018.82 1h2.36a1 1 0 01.98.804l.331 1.652a6.993 6.993 0 011.929 1.115l1.598-.54a1 1 0 011.186.447l1.18 2.044a1 1 0 01-.205 1.251l-1.267 1.113a7.047 7.047 0 010 2.228l1.267 1.113a1 1 0 01.206 1.25l-1.18 2.045a1 1 0 01-1.187.447l-1.598-.54a6.993 6.993 0 01-1.929 1.115l-.33 1.652a1 1 0 01-.98.804H8.82a1 1 0 01-.98-.804l-.331-1.652a6.993 6.993 0 01-1.929-1.115l-1.598.54a1 1 0 01-1.186-.447l-1.18-2.044a1 1 0 01.205-1.251l1.267-1.114a7.05 7.05 0 010-2.227L1.821 7.773a1 1 0 01-.206-1.25l1.18-2.045a1 1 0 011.187-.447l1.598.54A6.993 6.993 0 017.51 3.456l.33-1.652zM10 13a3 3 0 100-6 3 3 0 000 6z"
      )
    end
  end

  def trigger_icon(classes: "h-3 w-3")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M8.485 2.495c.673-1.167 2.357-1.167 3.03 0l6.28 10.875c.673 1.167-.17 2.625-1.516 2.625H3.72c-1.347 0-2.189-1.458-1.515-2.625L8.485 2.495zM10 5a.75.75 0 01.75.75v3.5a.75.75 0 01-1.5 0v-3.5A.75.75 0 0110 5zm0 9a1 1 0 100-2 1 1 0 000 2z"
      )
    end
  end

  def wound_icon(classes: "h-3.5 w-3.5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M10.65 2.46a.75.75 0 00-1.3 0C7.86 5.08 4.5 9.03 4.5 12.25a5.5 5.5 0 1011 0c0-3.22-3.36-7.17-4.85-9.79zM7.75 12.25a2.25 2.25 0 002.25 2.25.75.75 0 010 1.5 3.75 3.75 0 01-3.75-3.75.75.75 0 011.5 0z"
      )
    end
  end

  def strain_icon(classes: "h-3.5 w-3.5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        d: "M11.983 1.907a.75.75 0 00-1.292-.657l-8.5 9.5A.75.75 0 002.75 12h6.572l-1.305 6.093a.75.75 0 001.292.657l8.5-9.5A.75.75 0 0017.25 8h-6.572l1.305-6.093z"
      )
    end
  end
end
