module IconHelper
  def list_icon(classes: "h-5 w-5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M6 4.75A.75.75 0 016.75 4h10.5a.75.75 0 010 1.5H6.75A.75.75 0 016 4.75zM6 10a.75.75 0 01.75-.75h10.5a.75.75 0 010 1.5H6.75A.75.75 0 016 10zm0 5.25a.75.75 0 01.75-.75h10.5a.75.75 0 010 1.5H6.75a.75.75 0 01-.75-.75zM1.99 4.75a1 1 0 011-1H3a1 1 0 011 1v.01a1 1 0 01-1 1h-.01a1 1 0 01-1-1v-.01zM1.99 10a1 1 0 011-1H3a1 1 0 011 1v.01a1 1 0 01-1 1h-.01a1 1 0 01-1-1V10zm0 5.25a1 1 0 011-1H3a1 1 0 011 1v.01a1 1 0 01-1 1h-.01a1 1 0 01-1-1v-.01z"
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

  def move_cross_icon(classes: "h-4 w-4")
    tag.svg(
      class: classes,
      viewBox: "0 0 20 20",
      fill: "none",
      stroke: "currentColor",
      "stroke-width": "1.4",
      "stroke-linecap": "round",
      "stroke-linejoin": "round",
      aria: { hidden: true }
    ) do
      tag.path(
        d: "M10 3v14M3 10h14M7.5 5.5L10 3l2.5 2.5M7.5 14.5L10 17l2.5-2.5M5.5 7.5L3 10l2.5 2.5M14.5 7.5L17 10l-2.5 2.5"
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

  def install_cyberware_icon(classes: "h-4 w-4")
    tag.svg(class: classes, viewBox: "0 0 24 24", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        transform: "translate(0.5 4.2) scale(0.78)",
        d: "M7.84 1.804A1 1 0 018.82 1h2.36a1 1 0 01.98.804l.331 1.652a6.993 6.993 0 011.929 1.115l1.598-.54a1 1 0 011.186.447l1.18 2.044a1 1 0 01-.205 1.251l-1.267 1.113a7.047 7.047 0 010 2.228l1.267 1.113a1 1 0 01.206 1.25l-1.18 2.045a1 1 0 01-1.187.447l-1.598-.54a6.993 6.993 0 01-1.929 1.115l-.33 1.652a1 1 0 01-.98.804H8.82a1 1 0 01-.98-.804l-.331-1.652a6.993 6.993 0 01-1.929-1.115l-1.598.54a1 1 0 01-1.186-.447l-1.18-2.044a1 1 0 01.205-1.251l1.267-1.114a7.05 7.05 0 010-2.227L1.821 7.773a1 1 0 01-.206-1.25l1.18-2.045a1 1 0 011.187-.447l1.598.54A6.993 6.993 0 017.51 3.456l.33-1.652zM10 13a3 3 0 100-6 3 3 0 000 6z"
      ) + tag.path(
        d: "M19.5 5.5v12.5M16.5 15l3 3 3-3",
        fill: "none",
        stroke: "currentColor",
        "stroke-width": "2",
        "stroke-linecap": "round",
        "stroke-linejoin": "round"
      )
    end
  end

  def uninstall_cyberware_icon(classes: "h-4 w-4")
    tag.svg(class: classes, viewBox: "0 0 24 24", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        transform: "translate(0.5 4.2) scale(0.78)",
        d: "M7.84 1.804A1 1 0 018.82 1h2.36a1 1 0 01.98.804l.331 1.652a6.993 6.993 0 011.929 1.115l1.598-.54a1 1 0 011.186.447l1.18 2.044a1 1 0 01-.205 1.251l-1.267 1.113a7.047 7.047 0 010 2.228l1.267 1.113a1 1 0 01.206 1.25l-1.18 2.045a1 1 0 01-1.187.447l-1.598-.54a6.993 6.993 0 01-1.929 1.115l-.33 1.652a1 1 0 01-.98.804H8.82a1 1 0 01-.98-.804l-.331-1.652a6.993 6.993 0 01-1.929-1.115l-1.598.54a1 1 0 01-1.186-.447l-1.18-2.044a1 1 0 01.205-1.251l1.267-1.114a7.05 7.05 0 010-2.227L1.821 7.773a1 1 0 01-.206-1.25l1.18-2.045a1 1 0 011.187-.447l1.598.54A6.993 6.993 0 017.51 3.456l.33-1.652zM10 13a3 3 0 100-6 3 3 0 000 6z"
      ) + tag.path(
        d: "M19.5 18.5V6M16.5 9l3-3 3 3",
        fill: "none",
        stroke: "currentColor",
        "stroke-width": "2",
        "stroke-linecap": "round",
        "stroke-linejoin": "round"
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

  def profile_silhouette_icon(classes: "h-full w-full")
    tag.svg(class: classes, viewBox: "0 0 24 24", fill: "currentColor", aria: { hidden: true }) do
      tag.circle(cx: 12, cy: 8.75, r: 4.25) +
        tag.path(d: "M3.5 24v-1.25c0-4.42 3.81-8 8.5-8s8.5 3.58 8.5 8V24H3.5z")
    end
  end

  def trash_restore_icon(classes: "h-4 w-4")
    tag.svg(class: classes, viewBox: "0 0 24 24", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        transform: "translate(0.5 3.6) scale(0.8)",
        d: "M8.75 1A2.75 2.75 0 006 3.75v.443c-.795.077-1.584.176-2.365.298a.75.75 0 10.23 1.482l.149-.022.841 10.518A2.75 2.75 0 007.596 19h4.807a2.75 2.75 0 002.742-2.53l.841-10.52.149.023a.75.75 0 00.23-1.482A41.03 41.03 0 0014 4.193V3.75A2.75 2.75 0 0011.25 1h-2.5zM10 4c.84 0 1.673.025 2.5.075V3.75c0-.69-.56-1.25-1.25-1.25h-2.5c-.69 0-1.25.56-1.25 1.25v.325C8.327 4.025 9.16 4 10 4zM8.58 7.72a.75.75 0 00-1.5.06l.3 7.5a.75.75 0 101.5-.06l-.3-7.5zm4.34.06a.75.75 0 10-1.5-.06l-.3 7.5a.75.75 0 101.5.06l.3-7.5z"
      ) + tag.path(
        d: "M19.5 18.5V6M16.5 9l3-3 3 3",
        fill: "none",
        stroke: "currentColor",
        "stroke-width": "2",
        "stroke-linecap": "round",
        "stroke-linejoin": "round"
      )
    end
  end

  def grid_icon(classes: "h-4 w-4")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M4.25 2A2.25 2.25 0 002 4.25v2.5A2.25 2.25 0 004.25 9h2.5A2.25 2.25 0 009 6.75v-2.5A2.25 2.25 0 006.75 2h-2.5zm0 9A2.25 2.25 0 002 13.25v2.5A2.25 2.25 0 004.25 18h2.5A2.25 2.25 0 009 15.75v-2.5A2.25 2.25 0 006.75 11h-2.5zm9-9A2.25 2.25 0 0011 4.25v2.5A2.25 2.25 0 0013.25 9h2.5A2.25 2.25 0 0018 6.75v-2.5A2.25 2.25 0 0015.75 2h-2.5zm0 9A2.25 2.25 0 0011 13.25v2.5A2.25 2.25 0 0013.25 18h2.5A2.25 2.25 0 0018 15.75v-2.5A2.25 2.25 0 0015.75 11h-2.5z"
      )
    end
  end

  def menu_icon(classes: "h-5 w-5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M2 4.75A.75.75 0 012.75 4h14.5a.75.75 0 010 1.5H2.75A.75.75 0 012 4.75zM2 10a.75.75 0 01.75-.75h14.5a.75.75 0 010 1.5H2.75A.75.75 0 012 10zm0 5.25a.75.75 0 01.75-.75h14.5a.75.75 0 010 1.5H2.75a.75.75 0 01-.75-.75z"
      )
    end
  end

  def dice_icon(classes: "h-4 w-4")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M3 3h14v14H3V3zm1.5 1.5v11h11v-11h-11zm2.25 1.75a1 1 0 110 2 1 1 0 010-2zm6.5 0a1 1 0 110 2 1 1 0 010-2zM10 9a1 1 0 110 2 1 1 0 010-2zm-3.25 3.75a1 1 0 110 2 1 1 0 010-2zm6.5 0a1 1 0 110 2 1 1 0 010-2z"
      )
    end
  end

  def plus_icon(classes: "h-4 w-4")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        d: "M10.75 4.75a.75.75 0 00-1.5 0v4.5h-4.5a.75.75 0 000 1.5h4.5v4.5a.75.75 0 001.5 0v-4.5h4.5a.75.75 0 000-1.5h-4.5v-4.5z"
      )
    end
  end

  def fatigue_icon(classes: "h-3.5 w-3.5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M3.5 5.75A1.75 1.75 0 001.75 7.5v5c0 .966.784 1.75 1.75 1.75h11.25A1.75 1.75 0 0016.5 12.5v-.75h.75a1 1 0 001-1v-1.5a1 1 0 00-1-1h-.75v-.75a1.75 1.75 0 00-1.75-1.75H3.5zm-.25 1.75a.25.25 0 01.25-.25h11.25a.25.25 0 01.25.25v5a.25.25 0 01-.25.25H3.5a.25.25 0 01-.25-.25v-5z"
      ) + tag.path(d: "M4.75 8.5h2v3h-2v-3z")
    end
  end

  def rest_icon(classes: "h-3.5 w-3.5")
    tag.svg(class: classes, viewBox: "0 0 20 20", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        "fill-rule": "evenodd",
        "clip-rule": "evenodd",
        d: "M7.455 2.004a.75.75 0 01.26.77 7 7 0 009.958 7.967.75.75 0 011.067.853A8.5 8.5 0 116.647 1.921a.75.75 0 01.808.083z"
      )
    end
  end

  def healing_icon(classes: "h-3.5 w-3.5")
    tag.svg(class: classes, viewBox: "0 0 24 24", fill: "currentColor", aria: { hidden: true }) do
      tag.path(
        d: "M10.75 8.5a.75.75 0 01.75-.75h1a.75.75 0 01.75.75v2.25h2.25a.75.75 0 01.75.75v1a.75.75 0 01-.75.75h-2.25v2.25a.75.75 0 01-.75.75h-1a.75.75 0 01-.75-.75v-2.25H8.5a.75.75 0 01-.75-.75v-1a.75.75 0 01.75-.75h2.25V8.5z"
      ) + tag.path(
        d: "M17.6 6.4A8 8 0 004 13M6.4 17.6A8 8 0 0020 11",
        fill: "none",
        stroke: "currentColor",
        "stroke-width": "2",
        "stroke-linecap": "round"
      ) + tag.path(
        d: "M1.8 12.2h4.4L4 15.8l-2.2-3.6zm16-.4h4.4L20 8.2l-2.2 3.6z",
        stroke: "currentColor",
        "stroke-width": "0.6",
        "stroke-linejoin": "round"
      )
    end
  end

  def chevron_down_icon(classes: "h-3.5 w-3.5", data: nil)
    tag.svg(viewBox: "0 0 20 20", fill: "none", class: classes, data: data, aria: { hidden: true }) do
      tag.path(
        d: "M5 7.5L10 12.5L15 7.5",
        stroke: "currentColor",
        "stroke-width": "1.75",
        "stroke-linecap": "round",
        "stroke-linejoin": "round"
      )
    end
  end

  def stat_hex_frame_svg(classes: "stat-hex-frame")
    tag.svg(
      class: classes,
      viewBox: "0 0 200 100",
      preserveAspectRatio: "none",
      aria: { hidden: true }
    ) do
      tag.polygon(
        class: "stat-hex-polygon",
        points: "14,1 186,1 199,12 199,34 160,99 40,99 1,34 1,12"
      )
    end
  end

  def stat_hex_narrow_frame_svg(classes: "stat-hex-frame")
    tag.svg(
      class: classes,
      viewBox: "0 0 120 100",
      preserveAspectRatio: "none",
      aria: { hidden: true }
    ) do
      tag.polygon(
        class: "stat-hex-polygon",
        points: "14,1 106,1 119,12 119,34 80,99 40,99 1,34 1,12"
      )
    end
  end

  def stat_hex_mobile_frame_svg(classes: "stat-hex-frame stat-hex-frame-mobile")
    tag.svg(
      class: classes,
      viewBox: "0 0 200 100",
      preserveAspectRatio: "none",
      aria: { hidden: true }
    ) do
      tag.polygon(
        class: "stat-hex-polygon",
        points: "14,1 199,1 199,56 140,99 1,99 1,10"
      )
    end
  end

  def stat_hex_mobile_triangle_svg(classes: "stat-hex-frame stat-hex-frame-mobile")
    tag.svg(
      class: classes,
      viewBox: "0 0 100 100",
      preserveAspectRatio: "none",
      aria: { hidden: true }
    ) do
      tag.polygon(
        class: "stat-hex-polygon",
        points: "38,2 62,2 98,82 88,98 12,98 2,82"
      )
    end
  end
end
