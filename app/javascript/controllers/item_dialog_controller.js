import { Controller } from "@hotwired/stimulus"

const MAX_SUGGESTIONS = 12
const DIE_SIDES = [4, 6, 8, 10, 12]
const CONDITION_MIN = 1
const CONDITION_MAX = 12

export default class extends Controller {
  static targets = [
    "frame",
    "catalogData",
    "catalogListWrapper",
    "catalogList",
    "nameInput",
    "descriptionInput",
    "usesMaxInput",
    "usesMaxDisplay",
    "usesMaxDecrement",
    "usesMaxIncrement",
    "diePanel",
    "dieSidesInput",
    "dieDisplay",
    "dieDecrement",
    "dieIncrement",
    "dualWieldWrapper",
    "dualWieldToggle",
    "protectionPanel",
    "protectionTypeCheckbox",
    "armorPanel",
    "armorOptionInput",
    "armorDisplay",
    "armorDecrement",
    "armorIncrement",
    "armorBonusToggle",
    "bufferPanel",
    "bufferOptionInput",
    "bufferDisplay",
    "bufferDecrement",
    "bufferIncrement",
    "bufferBonusToggle",
    "triggerPanel",
    "triggerDieSidesInput",
    "triggerDieDisplay",
    "triggerDieDecrement",
    "triggerDieIncrement",
    "triggerEffectInput",
    "consumablePanel",
    "cyberwareSubtypesPanel",
    "cyberwareSubtypeCheckbox",
    "fixedCategoryInput",
    "containerKindInput",
    "numberInput",
    "sizeRadio",
    "bulkyInput",
    "pettyInput",
    "nonPettyCategoryOption",
    "gearTagsPanel",
    "tagCheckbox",
    "categoryRadio",
    "conditionPreviewData",
    "conditionKindRadio",
    "woundSourcePanel",
    "strainSourcePanel",
    "conditionSeverityInput",
    "conditionSeverityDisplay",
    "conditionSeverityDecrement",
    "conditionSeverityIncrement",
    "conditionSourceRadio",
    "conditionSourceInput",
    "conditionPreviewInjury",
    "conditionPreviewTier",
    "conditionPreviewEffect"
  ]

  connect() {
    this.catalogItems = []
    this.filteredCatalogItems = []
    this.activeCatalogIndex = -1
    this.closeCatalogTimer = null
    this.conditionTables = {}
  }

  disconnect() {
    this.clearCloseCatalogTimer()
  }

  open() {
    if (!this.frameTarget.querySelector("[data-item-dialog-content]")) {
      this.clearFrame()
      return
    }

    if (!this.element.open) {
      this.element.showModal()
    }

    this.loadCatalogItems()
    this.loadConditionTable()
    this.closeCatalog()
    this.syncPettyState()
    this.syncCategoryPanels()
    this.syncDieStepper()
    this.syncProtectionPanels()
    this.syncTriggerStepper()
    this.syncUsesMaxStepper()
    this.syncConditionKind()
    this.syncConditionPreview()

    const autofocusEl = this.frameTarget.querySelector("[data-autofocus]")
    if (autofocusEl) {
      autofocusEl.focus()
      if (autofocusEl.type === "text" && typeof autofocusEl.setSelectionRange === "function") {
        const length = autofocusEl.value.length
        autofocusEl.setSelectionRange(length, length)
      }
    }
  }

  loadCatalogItems() {
    if (!this.hasCatalogDataTarget) {
      this.catalogItems = []
      return
    }

    try {
      const parsed = JSON.parse(this.catalogDataTarget.dataset.catalogItems || "[]")
      this.catalogItems = Array.isArray(parsed) ? parsed : []
    } catch (_) {
      this.catalogItems = []
    }
  }

  loadConditionTable() {
    if (!this.hasConditionPreviewDataTarget) {
      this.conditionTables = {}
      return
    }

    try {
      const parsed = JSON.parse(this.conditionPreviewDataTarget.dataset.conditionTables || "{}")
      this.conditionTables = parsed && typeof parsed === "object" ? parsed : {}
    } catch (_) {
      this.conditionTables = {}
    }
  }

  searchCatalog() {
    this.clearCloseCatalogTimer()
    if (!this.hasNameInputTarget || !this.hasCatalogListTarget || !this.hasCatalogListWrapperTarget) return

    const query = this.nameInputTarget.value.trim().toLowerCase()
    if (query === "") {
      this.closeCatalog()
      return
    }

    const words = query.split(/\s+/)
    const matches = this.catalogItems.filter((item) => {
      const haystack = [
        item.name || "",
        item.group_label || "",
        Array.isArray(item.tag_names) ? item.tag_names.join(" ") : ""
      ].join(" ").toLowerCase()

      return words.every((word) => haystack.includes(word))
    })

    matches.sort((a, b) => this.rankCatalogMatch(a, query) - this.rankCatalogMatch(b, query))
    this.filteredCatalogItems = matches.slice(0, MAX_SUGGESTIONS)

    if (this.filteredCatalogItems.length === 0) {
      this.closeCatalog()
      return
    }

    this.activeCatalogIndex = -1
    this.renderCatalogSuggestions()
    this.catalogListWrapperTarget.classList.remove("hidden")
    this.nameInputTarget.setAttribute("aria-expanded", "true")
    this.nameInputTarget.removeAttribute("aria-activedescendant")
  }

  rankCatalogMatch(item, query) {
    const name = (item.name || "").toLowerCase()
    if (name.startsWith(query)) return 0
    if (name.includes(query)) return 1
    return 2
  }

  renderCatalogSuggestions() {
    const fragment = document.createDocumentFragment()

    this.filteredCatalogItems.forEach((item, index) => {
      const li = document.createElement("li")
      li.role = "option"
      li.id = `catalog_option_${index}`
      li.setAttribute("aria-selected", "false")

      const button = document.createElement("button")
      button.type = "button"
      button.className = "flex w-full min-h-11 cursor-pointer flex-col items-start justify-center gap-0.5 px-3 py-2 text-left transition hover:bg-control-hover"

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

      button.addEventListener("pointerdown", (event) => {
        event.preventDefault()
        this.clearCloseCatalogTimer()
      })
      button.addEventListener("click", (event) => {
        event.preventDefault()
        this.selectCatalogItem(item)
      })

      li.appendChild(button)
      fragment.appendChild(li)
    })

    this.catalogListTarget.replaceChildren(fragment)
  }

  handleCatalogKeydown(event) {
    if (event.isComposing) return
    if (!this.hasCatalogListWrapperTarget || this.catalogListWrapperTarget.classList.contains("hidden")) return
    if (this.filteredCatalogItems.length === 0) return

    if (event.key === "ArrowDown") {
      event.preventDefault()
      const nextIndex = (this.activeCatalogIndex + 1) % this.filteredCatalogItems.length
      this.setActiveCatalogIndex(nextIndex)
    } else if (event.key === "ArrowUp") {
      event.preventDefault()
      const prevIndex = this.activeCatalogIndex <= 0
        ? this.filteredCatalogItems.length - 1
        : this.activeCatalogIndex - 1
      this.setActiveCatalogIndex(prevIndex)
    } else if (event.key === "Enter" && this.activeCatalogIndex >= 0) {
      event.preventDefault()
      const selected = this.filteredCatalogItems[this.activeCatalogIndex]
      if (selected) {
        this.selectCatalogItem(selected)
      }
    } else if (event.key === "Escape") {
      event.preventDefault()
      event.stopPropagation()
      this.closeCatalog()
    }
  }

  setActiveCatalogIndex(index) {
    this.activeCatalogIndex = index
    const options = Array.from(this.catalogListTarget.querySelectorAll("[role='option']"))

    options.forEach((option, idx) => {
      const isActive = idx === index
      option.setAttribute("aria-selected", isActive ? "true" : "false")
      const button = option.querySelector("button")
      if (button) {
        button.classList.toggle("bg-control-hover", isActive)
      }
      if (isActive) {
        this.nameInputTarget.setAttribute("aria-activedescendant", option.id)
        option.scrollIntoView({ block: "nearest" })
      }
    })
  }

  selectCatalogItem(item) {
    this.clearCloseCatalogTimer()

    if (this.hasNameInputTarget) {
      this.nameInputTarget.value = item.name || ""
    }
    if (this.hasDescriptionInputTarget) {
      this.descriptionInputTarget.value = item.description || ""
    }

    if (!this.hasCategoryRadioTarget && !this.hasFixedCategoryInputTarget) {
      if (this.hasNumberInputTarget && item.capacity != null) {
        this.numberInputTarget.value = String(item.capacity)
      }
      if (this.hasContainerKindInputTarget && item.kind) {
        this.containerKindInputTarget.value = item.kind
      }
      this.closeCatalog()
      return
    }

    const category = this.hasFixedCategoryInputTarget
      ? this.fixedCategoryInputTarget.value
      : (item.item_category || "gear")

    if (this.hasCategoryRadioTarget) {
      this.categoryRadioTargets.forEach((radio) => {
        radio.checked = radio.value === category
      })
    }

    const subtypes = Array.isArray(item.cyberware_subtypes) && item.cyberware_subtypes.length > 0
      ? item.cyberware_subtypes
      : ["utility"]
    this.cyberwareSubtypeCheckboxTargets.forEach((checkbox) => {
      checkbox.checked = subtypes.includes(checkbox.value)
    })

    this.syncCategoryPanels()

    if (this.hasDualWieldToggleTarget) {
      this.dualWieldToggleTarget.checked = Boolean(item.dual_wield)
    }

    if (this.hasDieSidesInputTarget) {
      this.setDieSides(item.die_sides != null ? item.die_sides : DIE_SIDES[0])
    }

    if (this.hasArmorOptionInputTarget || this.hasBufferOptionInputTarget) {
      const hasArmor = Boolean(item.armor_option)
      const hasBuffer = Boolean(item.buffer_option)
      const checkArmor = hasArmor || !hasBuffer

      this.protectionTypeCheckboxTargets.forEach((checkbox) => {
        if (checkbox.value === "armor") checkbox.checked = checkArmor
        if (checkbox.value === "buffer") checkbox.checked = hasBuffer
      })

      if (hasArmor) {
        const parsed = this.parseProtectionOption(item.armor_option)
        this.setDefense("armor", parsed.value, parsed.bonus)
      } else if (this.hasArmorOptionInputTarget) {
        this.armorOptionInputTarget.value = ""
      }

      if (hasBuffer) {
        const parsed = this.parseProtectionOption(item.buffer_option)
        this.setDefense("buffer", parsed.value, parsed.bonus)
      } else if (this.hasBufferOptionInputTarget) {
        this.bufferOptionInputTarget.value = ""
      }

      this.syncProtectionPanels()
    }

    if (this.hasTriggerDieSidesInputTarget) {
      this.setTriggerDieSides(item.trigger_die_sides != null ? item.trigger_die_sides : DIE_SIDES[0])
    }

    if (this.hasTriggerEffectInputTarget) {
      this.triggerEffectInputTarget.value = item.trigger_effect || ""
    }

    if (this.hasUsesMaxInputTarget) {
      this.setUsesMax(item.uses_max != null ? item.uses_max : 1)
    }

    const itemSize = item.petty ? "petty" : (item.bulky ? "bulky" : "standard")
    if (this.hasSizeRadioTarget) {
      this.sizeRadioTargets.forEach((radio) => {
        radio.checked = radio.value === itemSize
      })
    }

    this.selectSize()

    const tags = Array.isArray(item.tag_names) ? item.tag_names : []
    this.tagCheckboxTargets.forEach((checkbox) => {
      checkbox.checked = !item.petty && tags.includes(checkbox.value)
    })

    this.closeCatalog()
  }

  scheduleCloseCatalog() {
    this.clearCloseCatalogTimer()
    this.closeCatalogTimer = setTimeout(() => {
      this.closeCatalog()
    }, 150)
  }

  clearCloseCatalogTimer() {
    if (this.closeCatalogTimer) {
      clearTimeout(this.closeCatalogTimer)
      this.closeCatalogTimer = null
    }
  }

  closeCatalog() {
    this.clearCloseCatalogTimer()
    this.filteredCatalogItems = []
    this.activeCatalogIndex = -1

    if (this.hasCatalogListTarget) {
      this.catalogListTarget.replaceChildren()
    }
    if (this.hasCatalogListWrapperTarget) {
      this.catalogListWrapperTarget.classList.add("hidden")
    }
    if (this.hasNameInputTarget) {
      this.nameInputTarget.setAttribute("aria-expanded", "false")
      this.nameInputTarget.removeAttribute("aria-activedescendant")
    }
  }

  selectCategory() {
    this.syncCategoryPanels()
  }

  selectedSize() {
    if (!this.hasSizeRadioTarget) return "standard"

    return this.sizeRadioTargets.find((radio) => radio.checked)?.value || "standard"
  }

  selectSize() {
    this.syncPettyState()
  }

  syncPettyState() {
    const size = this.hasSizeRadioTarget
      ? this.selectedSize()
      : (this.hasPettyInputTarget && this.pettyInputTarget.value === "1" ? "petty" : "standard")
    const isPetty = size === "petty"

    if (this.hasBulkyInputTarget) {
      this.bulkyInputTarget.value = size === "bulky" ? "1" : "0"
    }
    if (this.hasPettyInputTarget) {
      this.pettyInputTarget.value = isPetty ? "1" : "0"
    }

    this.nonPettyCategoryOptionTargets.forEach((wrapper) => {
      wrapper.classList.toggle("hidden", isPetty)
      wrapper.querySelectorAll("input").forEach((input) => {
        input.disabled = isPetty
      })
    })

    if (isPetty && this.hasCategoryRadioTarget) {
      const current = this.selectedCategory()
      if (current !== "gear" && current !== "consumable") {
        const gearRadio = this.categoryRadioTargets.find((radio) => radio.value === "gear")
        if (gearRadio) gearRadio.checked = true
      }
    }

    if (this.hasGearTagsPanelTarget) {
      this.togglePanel(this.gearTagsPanelTarget, !isPetty)
      if (isPetty) {
        this.tagCheckboxTargets.forEach((checkbox) => {
          checkbox.checked = false
        })
      }
    }

    this.syncCategoryPanels()
  }

  selectCyberwareSubtype() {
    const anyChecked = this.cyberwareSubtypeCheckboxTargets.some((cb) => cb.checked)
    if (!anyChecked && this.hasCyberwareSubtypeCheckboxTarget) {
      const utility = this.cyberwareSubtypeCheckboxTargets.find((cb) => cb.value === "utility")
      if (utility) utility.checked = true
    }
    this.syncCategoryPanels()
  }

  selectedCategory() {
    if (this.hasFixedCategoryInputTarget) {
      return this.fixedCategoryInputTarget.value || "cyberware"
    }
    if (!this.hasCategoryRadioTarget) return null

    return this.categoryRadioTargets.find((radio) => radio.checked)?.value || "gear"
  }

  syncCategoryPanels() {
    const selected = this.selectedCategory()
    if (!selected) return

    const isCyberware = selected === "cyberware"
    const activeSubtypes = isCyberware
      ? this.cyberwareSubtypeCheckboxTargets.filter((cb) => cb.checked).map((cb) => cb.value)
      : []

    if (this.hasCyberwareSubtypesPanelTarget) {
      this.togglePanel(this.cyberwareSubtypesPanelTarget, isCyberware)
    }

    const showDie = selected === "weapon" || selected === "hack" || (isCyberware && activeSubtypes.includes("weapon"))
    const showDualWield = showDie && selected !== "hack"
    if (this.hasDiePanelTarget) {
      this.togglePanel(this.diePanelTarget, showDie)
      if (this.hasDualWieldWrapperTarget) {
        this.togglePanel(this.dualWieldWrapperTarget, showDualWield)
      }
      if (showDie) this.syncDieStepper()
    }

    const showProtection = selected === "protection" || (isCyberware && activeSubtypes.includes("protection"))
    if (this.hasProtectionPanelTarget) {
      this.togglePanel(this.protectionPanelTarget, showProtection)
      if (showProtection) this.syncProtectionPanels()
    }

    const showTrigger = isCyberware && activeSubtypes.includes("trigger")
    if (this.hasTriggerPanelTarget) {
      this.togglePanel(this.triggerPanelTarget, showTrigger)
      if (showTrigger) this.syncTriggerStepper()
    }

    const showConsumable = selected === "consumable"
    if (this.hasConsumablePanelTarget) {
      this.togglePanel(this.consumablePanelTarget, showConsumable)
      if (showConsumable) this.syncUsesMaxStepper()
    }
  }

  togglePanel(panel, active) {
    panel.classList.toggle("hidden", !active)
    panel.querySelectorAll("input, select, textarea").forEach((el) => {
      el.disabled = !active
    })
  }

  close(event) {
    if (event) {
      event.preventDefault()
      event.stopPropagation()
    }

    if (this.element.open) {
      this.element.close()
    }
  }

  startMove(event) {
    event.preventDefault()
    event.stopPropagation()

    const { itemId, itemName, itemMoveUrl } = event.currentTarget.dataset
    this.close()
    if (!itemId) return

    this.dispatch("move", { detail: { itemId, itemName, itemMoveUrl } })
  }

  handleSubmitEnd(event) {
    if (!event.detail.success) return

    if (event.target?.dataset?.keepDialogOpen !== "true") {
      this.close()
    }
    window.Turbo.visit(window.location.href, { action: "replace" })
  }

  recordPointerDown(event) {
    this.pointerDownOnBackdrop = event.target === this.element
  }

  backdropClick(event) {
    if (event.target === this.element && this.pointerDownOnBackdrop) {
      this.close()
    }
    this.pointerDownOnBackdrop = false
  }

  clearFrame() {
    this.clearCloseCatalogTimer()
    this.catalogItems = []
    this.filteredCatalogItems = []
    this.activeCatalogIndex = -1
    this.conditionTables = {}
    this.frameTarget.innerHTML = ""
    this.frameTarget.removeAttribute("src")
  }

  decrementDie(event) {
    event.preventDefault()
    const index = DIE_SIDES.indexOf(this.currentDieSides())
    if (index > 0) {
      this.setDieSides(DIE_SIDES[index - 1])
    }
  }

  incrementDie(event) {
    event.preventDefault()
    const index = DIE_SIDES.indexOf(this.currentDieSides())
    if (index >= 0 && index < DIE_SIDES.length - 1) {
      this.setDieSides(DIE_SIDES[index + 1])
    }
  }

  currentDieSides() {
    if (!this.hasDieSidesInputTarget) return DIE_SIDES[0]

    const parsed = parseInt(this.dieSidesInputTarget.value, 10)
    return DIE_SIDES.includes(parsed) ? parsed : DIE_SIDES[0]
  }

  syncDieStepper() {
    if (!this.hasDieSidesInputTarget) return

    this.setDieSides(this.currentDieSides())
  }

  toggleDualWield() {
    this.syncDieStepper()
  }

  dualWieldActive() {
    if (!this.hasDualWieldToggleTarget) return false
    if (this.dualWieldToggleTarget.disabled) return false
    if (this.hasDualWieldWrapperTarget && this.dualWieldWrapperTarget.classList.contains("hidden")) return false

    return this.dualWieldToggleTarget.checked
  }

  setDieSides(sides) {
    const parsed = parseInt(sides, 10)
    const valid = DIE_SIDES.includes(parsed) ? parsed : DIE_SIDES[0]
    const label = this.dualWieldActive() ? `d${valid}+d${valid}` : `d${valid}`

    if (this.hasDieSidesInputTarget) {
      this.dieSidesInputTarget.value = String(valid)
    }
    if (this.hasDieDisplayTarget) {
      this.dieDisplayTarget.textContent = label
    }
    if (this.hasDieDecrementTarget) {
      this.dieDecrementTarget.disabled = valid <= DIE_SIDES[0]
    }
    if (this.hasDieIncrementTarget) {
      this.dieIncrementTarget.disabled = valid >= DIE_SIDES[DIE_SIDES.length - 1]
    }
  }

  toggleProtectionType(event) {
    const anyChecked = this.protectionTypeCheckboxTargets.some((cb) => cb.checked)
    if (!anyChecked) {
      if (event?.currentTarget) {
        event.currentTarget.checked = true
      } else {
        const armorCheckbox = this.protectionTypeCheckboxTargets.find((cb) => cb.value === "armor")
        if (armorCheckbox) armorCheckbox.checked = true
      }
    }
    this.syncProtectionPanels()
  }

  decrementArmor(event) {
    event.preventDefault()
    this.adjustDefense("armor", -1)
  }

  incrementArmor(event) {
    event.preventDefault()
    this.adjustDefense("armor", 1)
  }

  toggleArmorBonus() {
    this.toggleDefenseBonus("armor")
  }

  decrementBuffer(event) {
    event.preventDefault()
    this.adjustDefense("buffer", -1)
  }

  incrementBuffer(event) {
    event.preventDefault()
    this.adjustDefense("buffer", 1)
  }

  toggleBufferBonus() {
    this.toggleDefenseBonus("buffer")
  }

  defenseTargets(type) {
    if (type === "buffer") {
      return {
        label: "Buffer",
        hasPanel: this.hasBufferPanelTarget,
        panel: this.hasBufferPanelTarget ? this.bufferPanelTarget : null,
        hasOptionInput: this.hasBufferOptionInputTarget,
        optionInput: this.hasBufferOptionInputTarget ? this.bufferOptionInputTarget : null,
        hasDisplay: this.hasBufferDisplayTarget,
        display: this.hasBufferDisplayTarget ? this.bufferDisplayTarget : null,
        hasDecrement: this.hasBufferDecrementTarget,
        decrement: this.hasBufferDecrementTarget ? this.bufferDecrementTarget : null,
        hasIncrement: this.hasBufferIncrementTarget,
        increment: this.hasBufferIncrementTarget ? this.bufferIncrementTarget : null,
        hasBonusToggle: this.hasBufferBonusToggleTarget,
        bonusToggle: this.hasBufferBonusToggleTarget ? this.bufferBonusToggleTarget : null
      }
    }

    return {
      label: "Armor",
      hasPanel: this.hasArmorPanelTarget,
      panel: this.hasArmorPanelTarget ? this.armorPanelTarget : null,
      hasOptionInput: this.hasArmorOptionInputTarget,
      optionInput: this.hasArmorOptionInputTarget ? this.armorOptionInputTarget : null,
      hasDisplay: this.hasArmorDisplayTarget,
      display: this.hasArmorDisplayTarget ? this.armorDisplayTarget : null,
      hasDecrement: this.hasArmorDecrementTarget,
      decrement: this.hasArmorDecrementTarget ? this.armorDecrementTarget : null,
      hasIncrement: this.hasArmorIncrementTarget,
      increment: this.hasArmorIncrementTarget ? this.armorIncrementTarget : null,
      hasBonusToggle: this.hasArmorBonusToggleTarget,
      bonusToggle: this.hasArmorBonusToggleTarget ? this.armorBonusToggleTarget : null
    }
  }

  parseProtectionOption(raw) {
    const str = String(raw || "").trim()
    const bonus = str.startsWith("+")
    const num = parseInt(str.replace("+", ""), 10)
    const value = Number.isNaN(num) ? 1 : Math.min(3, Math.max(1, num))
    return { value, bonus }
  }

  currentDefenseState(type) {
    const targets = this.defenseTargets(type)
    if (!targets.hasOptionInput || !targets.optionInput.value) return { value: 1, bonus: false }

    return this.parseProtectionOption(targets.optionInput.value)
  }

  adjustDefense(type, delta) {
    const { value, bonus } = this.currentDefenseState(type)
    this.setDefense(type, value + delta, bonus)
  }

  toggleDefenseBonus(type) {
    const targets = this.defenseTargets(type)
    const { value } = this.currentDefenseState(type)
    const bonus = targets.hasBonusToggle ? targets.bonusToggle.checked : false
    this.setDefense(type, value, bonus)
  }

  syncProtectionPanels() {
    if (!this.hasProtectionPanelTarget || this.protectionPanelTarget.classList.contains("hidden")) return

    let checkedTypes = this.protectionTypeCheckboxTargets.filter((cb) => cb.checked).map((cb) => cb.value)
    if (checkedTypes.length === 0 && this.hasProtectionTypeCheckboxTarget) {
      const armorCheckbox = this.protectionTypeCheckboxTargets.find((cb) => cb.value === "armor")
      if (armorCheckbox) {
        armorCheckbox.checked = true
        checkedTypes = ["armor"]
      }
    }

    ["armor", "buffer"].forEach((type) => {
      const targets = this.defenseTargets(type)
      const active = checkedTypes.includes(type)

      if (targets.hasPanel) {
        this.togglePanel(targets.panel, active)
      }

      if (active) {
        const { value, bonus } = this.currentDefenseState(type)
        this.setDefense(type, value, bonus)
      } else if (targets.hasOptionInput) {
        targets.optionInput.value = ""
      }
    })
  }

  setDefense(type, value, bonus) {
    const targets = this.defenseTargets(type)
    const clamped = Math.min(3, Math.max(1, parseInt(value, 10) || 1))
    const formatted = bonus ? `+${clamped}` : String(clamped)

    if (targets.hasOptionInput) {
      targets.optionInput.value = formatted
    }
    if (targets.hasBonusToggle) {
      targets.bonusToggle.checked = Boolean(bonus)
    }
    if (targets.hasDisplay) {
      targets.display.textContent = `${formatted} ${targets.label}`
    }
    if (targets.hasDecrement) {
      targets.decrement.disabled = clamped <= 1
    }
    if (targets.hasIncrement) {
      targets.increment.disabled = clamped >= 3
    }
  }

  decrementTriggerDie(event) {
    event.preventDefault()
    const index = DIE_SIDES.indexOf(this.currentTriggerDieSides())
    if (index > 0) {
      this.setTriggerDieSides(DIE_SIDES[index - 1])
    }
  }

  incrementTriggerDie(event) {
    event.preventDefault()
    const index = DIE_SIDES.indexOf(this.currentTriggerDieSides())
    if (index >= 0 && index < DIE_SIDES.length - 1) {
      this.setTriggerDieSides(DIE_SIDES[index + 1])
    }
  }

  currentTriggerDieSides() {
    if (!this.hasTriggerDieSidesInputTarget) return DIE_SIDES[0]

    const parsed = parseInt(this.triggerDieSidesInputTarget.value, 10)
    return DIE_SIDES.includes(parsed) ? parsed : DIE_SIDES[0]
  }

  syncTriggerStepper() {
    if (!this.hasTriggerDieSidesInputTarget) return

    this.setTriggerDieSides(this.currentTriggerDieSides())
  }

  setTriggerDieSides(sides) {
    const parsed = parseInt(sides, 10)
    const valid = DIE_SIDES.includes(parsed) ? parsed : DIE_SIDES[0]

    if (this.hasTriggerDieSidesInputTarget) {
      this.triggerDieSidesInputTarget.value = String(valid)
    }
    if (this.hasTriggerDieDisplayTarget) {
      this.triggerDieDisplayTarget.textContent = `d${valid}`
    }
    if (this.hasTriggerDieDecrementTarget) {
      this.triggerDieDecrementTarget.disabled = valid <= DIE_SIDES[0]
    }
    if (this.hasTriggerDieIncrementTarget) {
      this.triggerDieIncrementTarget.disabled = valid >= DIE_SIDES[DIE_SIDES.length - 1]
    }
  }

  decrementUsesMax(event) {
    event.preventDefault()
    const current = this.currentUsesMax()
    this.setUsesMax(current - 1)
  }

  incrementUsesMax(event) {
    event.preventDefault()
    const current = this.currentUsesMax()
    this.setUsesMax(current + 1)
  }

  currentUsesMax() {
    if (!this.hasUsesMaxInputTarget) return 1

    const parsed = parseInt(this.usesMaxInputTarget.value, 10)
    return Number.isNaN(parsed) ? 1 : parsed
  }

  syncUsesMaxStepper() {
    if (!this.hasUsesMaxInputTarget) return

    this.setUsesMax(this.currentUsesMax())
  }

  setUsesMax(value) {
    const clamped = Math.min(999, Math.max(1, parseInt(value, 10) || 1))
    if (this.hasUsesMaxInputTarget) {
      this.usesMaxInputTarget.value = String(clamped)
    }
    if (this.hasUsesMaxDisplayTarget) {
      this.usesMaxDisplayTarget.textContent = String(clamped)
    }
    if (this.hasUsesMaxDecrementTarget) {
      this.usesMaxDecrementTarget.disabled = clamped <= 1
    }
    if (this.hasUsesMaxIncrementTarget) {
      this.usesMaxIncrementTarget.disabled = clamped >= 999
    }
  }

  decrementConditionSeverity(event) {
    event.preventDefault()
    this.setConditionSeverity(this.currentConditionSeverity() - 1)
  }

  incrementConditionSeverity(event) {
    event.preventDefault()
    this.setConditionSeverity(this.currentConditionSeverity() + 1)
  }

  selectedConditionKind() {
    if (!this.hasConditionKindRadioTarget) return "wound"

    return this.conditionKindRadioTargets.find((radio) => radio.checked)?.value || "wound"
  }

  selectConditionKind() {
    this.syncConditionKind()
  }

  syncConditionKind() {
    if (!this.hasConditionKindRadioTarget) return

    const kind = this.selectedConditionKind()
    const isStrain = kind === "strain"

    if (this.hasWoundSourcePanelTarget) {
      this.togglePanel(this.woundSourcePanelTarget, !isStrain)
    }
    if (this.hasStrainSourcePanelTarget) {
      this.togglePanel(this.strainSourcePanelTarget, isStrain)
    }
    if (!isStrain && this.hasConditionSourceRadioTarget) {
      const anyChecked = this.conditionSourceRadioTargets.some((radio) => radio.checked)
      if (!anyChecked) {
        const gunshot = this.conditionSourceRadioTargets.find((radio) => radio.value === "gunshot")
        if (gunshot) gunshot.checked = true
      }
    }

    this.syncConditionPreview()
  }

  selectConditionSource() {
    this.syncConditionPreview()
  }

  currentConditionSeverity() {
    if (!this.hasConditionSeverityInputTarget) return CONDITION_MIN

    const parsed = parseInt(this.conditionSeverityInputTarget.value, 10)
    return Number.isNaN(parsed) ? CONDITION_MIN : Math.min(CONDITION_MAX, Math.max(CONDITION_MIN, parsed))
  }

  setConditionSeverity(value) {
    const clamped = Math.min(CONDITION_MAX, Math.max(CONDITION_MIN, parseInt(value, 10) || CONDITION_MIN))
    if (this.hasConditionSeverityInputTarget) {
      this.conditionSeverityInputTarget.value = String(clamped)
    }
    if (this.hasConditionSeverityDisplayTarget) {
      this.conditionSeverityDisplayTarget.textContent = String(clamped)
    }
    if (this.hasConditionSeverityDecrementTarget) {
      this.conditionSeverityDecrementTarget.disabled = clamped <= CONDITION_MIN
    }
    if (this.hasConditionSeverityIncrementTarget) {
      this.conditionSeverityIncrementTarget.disabled = clamped >= CONDITION_MAX
    }
    this.syncConditionPreview()
  }

  syncConditionPreview() {
    if (!this.hasConditionPreviewDataTarget) return

    const kind = this.selectedConditionKind()
    const table = Array.isArray(this.conditionTables[kind]) ? this.conditionTables[kind] : []
    if (table.length === 0) return

    const severity = this.currentConditionSeverity()
    const source = kind === "strain"
      ? "stress"
      : (this.hasConditionSourceRadioTarget
        ? (this.conditionSourceRadioTargets.find((r) => r.checked)?.value || "gunshot")
        : "gunshot")

    const row = table.find((entry) => severity >= entry.min && severity <= entry.max)
    if (!row) return

    const injury = (row.injuries && row.injuries[source]) || ""
    if (this.hasConditionPreviewInjuryTarget) {
      this.conditionPreviewInjuryTarget.textContent = injury
    }
    if (this.hasConditionPreviewTierTarget) {
      this.conditionPreviewTierTarget.textContent = row.tier || ""
    }
    if (this.hasConditionPreviewEffectTarget) {
      this.conditionPreviewEffectTarget.textContent = row.effect || ""
    }
  }

  decrementNumber(event) {
    event.preventDefault()
    this.adjustNumberInput(-1)
  }

  incrementNumber(event) {
    event.preventDefault()
    this.adjustNumberInput(1)
  }

  adjustNumberInput(delta) {
    if (!this.hasNumberInputTarget) return

    const min = this.numberInputTarget.min !== "" ? parseInt(this.numberInputTarget.min, 10) : 0
    const max = this.numberInputTarget.max !== "" ? parseInt(this.numberInputTarget.max, 10) : Infinity
    const parsed = parseInt(this.numberInputTarget.value, 10)
    const current = Number.isNaN(parsed) ? min : parsed
    const next = Math.min(max, Math.max(min, current + delta))
    this.numberInputTarget.value = String(next)
  }
}
