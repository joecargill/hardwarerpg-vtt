// Reusable combobox search and keyboard navigation for catalog items and transport presets.
// Dispatches: catalog-autocomplete:select ({ item })
import { Controller } from "@hotwired/stimulus"

const MAX_SUGGESTIONS = 12

export default class extends Controller {
  static targets = ["input", "listWrapper", "list"]
  static values = {
    items: { type: Array, default: [] }
  }

  connect() {
    this.filteredItems = []
    this.activeIndex = -1
    this.closeTimer = null
    this.#close()
  }

  disconnect() {
    this.#clearCloseTimer()
  }

  search() {
    this.#clearCloseTimer()
    if (!this.hasInputTarget || !this.hasListTarget || !this.hasListWrapperTarget) return

    const query = this.inputTarget.value.trim().toLowerCase()
    if (query === "") {
      this.#close()
      return
    }

    const words = query.split(/\s+/)
    const matches = this.itemsValue.filter((item) => {
      const haystack = [
        item.name || "",
        item.group_label || "",
        Array.isArray(item.tag_names) ? item.tag_names.join(" ") : ""
      ].join(" ").toLowerCase()

      return words.every((word) => haystack.includes(word))
    })

    matches.sort((a, b) => this.#rankMatch(a, query) - this.#rankMatch(b, query))
    this.filteredItems = matches.slice(0, MAX_SUGGESTIONS)

    if (this.filteredItems.length === 0) {
      this.#close()
      return
    }

    this.activeIndex = -1
    this.#renderSuggestions()
    this.listWrapperTarget.classList.remove("hidden")
    this.inputTarget.setAttribute("aria-expanded", "true")
    this.inputTarget.removeAttribute("aria-activedescendant")
  }

  keydown(event) {
    if (event.isComposing) return
    if (!this.hasListWrapperTarget || this.listWrapperTarget.classList.contains("hidden")) return
    if (this.filteredItems.length === 0) return

    if (event.key === "ArrowDown") {
      event.preventDefault()
      const nextIndex = (this.activeIndex + 1) % this.filteredItems.length
      this.#setActiveIndex(nextIndex)
    } else if (event.key === "ArrowUp") {
      event.preventDefault()
      const prevIndex = this.activeIndex <= 0
        ? this.filteredItems.length - 1
        : this.activeIndex - 1
      this.#setActiveIndex(prevIndex)
    } else if (event.key === "Enter" && this.activeIndex >= 0) {
      event.preventDefault()
      const selected = this.filteredItems[this.activeIndex]
      if (selected) {
        this.#select(selected)
      }
    } else if (event.key === "Escape") {
      event.preventDefault()
      // Stop propagation so Escape dismisses suggestions without closing the parent <dialog>.
      event.stopPropagation()
      this.#close()
    }
  }

  scheduleClose() {
    this.#clearCloseTimer()
    this.closeTimer = setTimeout(() => {
      this.#close()
    }, 150)
  }

  #rankMatch(item, query) {
    const name = (item.name || "").toLowerCase()
    if (name.startsWith(query)) return 0
    if (name.includes(query)) return 1
    return 2
  }

  #renderSuggestions() {
    const fragment = document.createDocumentFragment()

    this.filteredItems.forEach((item, index) => {
      const li = document.createElement("li")
      li.role = "option"
      li.id = `catalog_option_${index}`
      li.setAttribute("aria-selected", "false")

      const button = document.createElement("button")
      button.type = "button"
      button.className = "flex w-full min-h-11 sm:min-h-9 cursor-pointer flex-col items-start justify-center gap-0.5 px-3 py-2 text-left transition hover:bg-control-hover"

      const topRow = document.createElement("div")
      topRow.className = "flex w-full items-baseline justify-between gap-2"

      const nameSpan = document.createElement("span")
      nameSpan.className = "truncate text-sm font-medium text-ink"
      nameSpan.textContent = item.name || ""

      const groupSpan = document.createElement("span")
      groupSpan.className = "shrink-0 text-[11px] text-ink-muted"
      groupSpan.textContent = item.group_label || ""

      topRow.appendChild(nameSpan)
      topRow.appendChild(groupSpan)
      button.appendChild(topRow)

      if (item.traits_summary) {
        const traitsSpan = document.createElement("span")
        traitsSpan.className = "truncate text-[11px] font-mono text-cyberware-ink"
        traitsSpan.textContent = item.traits_summary
        button.appendChild(traitsSpan)
      }

      // Prevent input blur from closing the list before the option click fires.
      button.addEventListener("pointerdown", (event) => {
        event.preventDefault()
        this.#clearCloseTimer()
      })
      button.addEventListener("click", (event) => {
        event.preventDefault()
        this.#select(item)
      })

      li.appendChild(button)
      fragment.appendChild(li)
    })

    this.listTarget.replaceChildren(fragment)
  }

  #setActiveIndex(index) {
    this.activeIndex = index
    const options = Array.from(this.listTarget.querySelectorAll("[role='option']"))

    options.forEach((option, idx) => {
      const isActive = idx === index
      option.setAttribute("aria-selected", isActive ? "true" : "false")
      const button = option.querySelector("button")
      if (button) {
        button.classList.toggle("bg-control-hover", isActive)
      }
      if (isActive) {
        this.inputTarget.setAttribute("aria-activedescendant", option.id)
        option.scrollIntoView({ block: "nearest" })
      }
    })
  }

  #select(item) {
    this.#clearCloseTimer()
    if (this.hasInputTarget) {
      this.inputTarget.value = item.name || ""
    }
    this.#close()
    this.dispatch("select", { detail: { item } })
  }

  #clearCloseTimer() {
    if (this.closeTimer) {
      clearTimeout(this.closeTimer)
      this.closeTimer = null
    }
  }

  #close() {
    this.#clearCloseTimer()
    this.filteredItems = []
    this.activeIndex = -1

    if (this.hasListTarget) {
      this.listTarget.replaceChildren()
    }
    if (this.hasListWrapperTarget) {
      this.listWrapperTarget.classList.add("hidden")
    }
    if (this.hasInputTarget) {
      this.inputTarget.setAttribute("aria-expanded", "false")
      this.inputTarget.removeAttribute("aria-activedescendant")
    }
  }
}
