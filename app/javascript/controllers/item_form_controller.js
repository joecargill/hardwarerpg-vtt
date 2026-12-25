// Coordinates item category, size/petty, cyberware subtype, CTL cost, attribute modifiers, dual-wield, and protection form state.
// Listens for: catalog-autocomplete:select -> applyCatalogItem, stepper:change -> syncDieDisplay / syncArmor / syncBuffer / syncCtlCost
import { Controller } from "@hotwired/stimulus"

const DIE_SIDES = [4, 6, 8, 10, 12]

export default class extends Controller {
  static targets = [
    "descriptionInput",
    "fixedCategoryInput",
    "categoryRadio",
    "nonPettyCategoryOption",
    "cyberwareSubtypesPanel",
    "cyberwareSubtypeCheckbox",
    "advancedPanel",
    "ctlCostInput",
    "ctlCostDisplay",
    "modifierOptionInput",
    "modifierToggle",
    "modifierStepperPanel",
    "modifierValueInput",
    "modifierDisplay",
    "diePanel",
    "dieSidesInput",
    "dieDisplay",
    "dualWieldWrapper",
    "dualWieldToggle",
    "protectionPanel",
    "protectionTypeCheckbox",
    "armorPanel",
    "armorOptionInput",
    "armorValueInput",
    "armorDisplay",
    "armorBonusToggle",
    "bufferPanel",
    "bufferOptionInput",
    "bufferValueInput",
    "bufferDisplay",
    "bufferBonusToggle",
    "triggerPanel",
    "triggerDieSidesInput",
    "triggerEffectInput",
    "consumablePanel",
    "usesMaxInput",
    "sizeRadio",
    "bulkyInput",
    "pettyInput",
    "gearTagsPanel",
    "tagCheckbox"
  ]

  connect() {
    this.#syncPettyState()
  }

  applyCatalogItem(event) {
    const item = event.detail?.item
    if (!item) return

    if (this.hasDescriptionInputTarget) {
      this.descriptionInputTarget.value = item.description || ""
    }

    const category = this.hasFixedCategoryInputTarget
      ? this.fixedCategoryInputTarget.value
      : (item.item_category || "gear")

    if (this.hasCategoryRadioTarget) {
      this.categoryRadioTargets.forEach((radio) => {
        radio.checked = radio.value === category
      })
    }

    const subtypes = Array.isArray(item.cyberware_subtypes) ? item.cyberware_subtypes : []
    this.cyberwareSubtypeCheckboxTargets.forEach((checkbox) => {
      checkbox.checked = subtypes.includes(checkbox.value)
    })

    this.#syncCategoryPanels()

    if (this.hasDualWieldToggleTarget) {
      this.dualWieldToggleTarget.checked = Boolean(item.dual_wield)
    }

    if (this.hasDieSidesInputTarget) {
      this.#setStepperInput(this.dieSidesInputTarget, item.die_sides != null ? item.die_sides : DIE_SIDES[0])
      this.syncDieDisplay()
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
        const parsed = this.#parseProtectionOption(item.armor_option)
        this.#applyDefense("armor", parsed.value, parsed.bonus)
      } else if (this.hasArmorOptionInputTarget) {
        this.armorOptionInputTarget.value = ""
      }

      if (hasBuffer) {
        const parsed = this.#parseProtectionOption(item.buffer_option)
        this.#applyDefense("buffer", parsed.value, parsed.bonus)
      } else if (this.hasBufferOptionInputTarget) {
        this.bufferOptionInputTarget.value = ""
      }

      this.#syncProtectionPanels()
    }

    if (this.hasTriggerDieSidesInputTarget) {
      this.#setStepperInput(
        this.triggerDieSidesInputTarget,
        item.trigger_die_sides != null ? item.trigger_die_sides : DIE_SIDES[0]
      )
    }

    if (this.hasTriggerEffectInputTarget) {
      this.triggerEffectInputTarget.value = item.trigger_effect || ""
    }

    if (this.hasUsesMaxInputTarget) {
      this.#setStepperInput(this.usesMaxInputTarget, item.uses_max != null ? item.uses_max : 1)
    }

    if (this.hasCtlCostInputTarget && category === "cyberware") {
      const defaultCtlCost = subtypes.includes("cosmetic") ? 0 : 1
      const ctlCost = item.cyberware_ctl_cost != null ? item.cyberware_ctl_cost : defaultCtlCost
      this.#setStepperInput(this.ctlCostInputTarget, ctlCost)
      this.syncCtlCost()
    }

    this.#applyCatalogAttributeModifiers(item)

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
  }

  selectCategory() {
    this.#syncCategoryPanels()
  }

  selectSize() {
    this.#syncPettyState()
  }

  selectCyberwareSubtype(event) {
    const changed = event?.currentTarget
    if (changed?.value === "cosmetic" && this.hasCtlCostInputTarget) {
      if (changed.checked) {
        this.#setStepperInput(this.ctlCostInputTarget, 0)
        this.syncCtlCost()
      } else if (this.ctlCostInputTarget.value === "0") {
        this.#setStepperInput(this.ctlCostInputTarget, 1)
        this.syncCtlCost()
      }
    }

    this.#syncCategoryPanels()
  }

  toggleDualWield() {
    this.syncDieDisplay()
  }

  syncDieDisplay() {
    if (!this.hasDieSidesInputTarget) return

    const parsed = parseInt(this.dieSidesInputTarget.value, 10)
    const valid = DIE_SIDES.includes(parsed) ? parsed : DIE_SIDES[0]
    const label = this.#dualWieldActive() ? `d${valid}+d${valid}` : `d${valid}`

    if (this.hasDieDisplayTarget) {
      this.dieDisplayTarget.textContent = label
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
    this.#syncProtectionPanels()
  }

  syncArmor() {
    this.#syncDefense("armor")
  }

  syncBuffer() {
    this.#syncDefense("buffer")
  }

  syncCtlCost() {
    if (!this.hasCtlCostInputTarget || !this.hasCtlCostDisplayTarget) return

    const cost = parseInt(this.ctlCostInputTarget.value, 10)
    const normalized = Number.isNaN(cost) ? 1 : cost
    this.ctlCostDisplayTarget.textContent = `${normalized} CTL`
  }

  toggleAttributeModifier(event) {
    const toggle = event.currentTarget
    const attr = toggle?.dataset?.modifierAttr
    const kind = toggle?.dataset?.modifierKind
    if (!attr || !kind) return

    const valueInput = this.modifierValueInputTargets.find(
      (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === kind
    )
    if (valueInput) {
      if (toggle.checked) {
        const parsed = parseInt(valueInput.value, 10)
        const defaultVal = kind === "set"
          ? (Number.isNaN(parsed) || parsed < 1 || parsed > 30 ? 10 : parsed)
          : (Number.isNaN(parsed) || parsed === 0 ? 1 : parsed)
        this.#setStepperInput(valueInput, defaultVal)
      } else {
        this.#setStepperInput(valueInput, kind === "set" ? 10 : 1)
      }
    }

    this.#syncAttributeModifierFor(attr)
  }

  syncAttributeModifier(event) {
    const attr = event.currentTarget?.dataset?.modifierAttr
    if (attr) this.#syncAttributeModifierFor(attr)
  }

  #selectedSize() {
    if (!this.hasSizeRadioTarget) return "standard"

    return this.sizeRadioTargets.find((radio) => radio.checked)?.value || "standard"
  }

  #syncPettyState() {
    const size = this.hasSizeRadioTarget
      ? this.#selectedSize()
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
      const current = this.#selectedCategory()
      if (current !== "gear" && current !== "consumable") {
        const gearRadio = this.categoryRadioTargets.find((radio) => radio.value === "gear")
        if (gearRadio) gearRadio.checked = true
      }
    }

    if (this.hasGearTagsPanelTarget) {
      this.#togglePanel(this.gearTagsPanelTarget, !isPetty)
      if (isPetty) {
        this.tagCheckboxTargets.forEach((checkbox) => {
          checkbox.checked = false
        })
      }
    }

    this.#syncCategoryPanels()
  }

  #selectedCategory() {
    if (this.hasFixedCategoryInputTarget) {
      return this.fixedCategoryInputTarget.value || "cyberware"
    }
    if (!this.hasCategoryRadioTarget) return null

    return this.categoryRadioTargets.find((radio) => radio.checked)?.value || "gear"
  }

  #syncCategoryPanels() {
    const selected = this.#selectedCategory()
    if (!selected) return

    const isCyberware = selected === "cyberware"
    if (this.hasCyberwareSubtypesPanelTarget) {
      this.#togglePanel(this.cyberwareSubtypesPanelTarget, isCyberware)
    }

    if (isCyberware) {
      const cosmeticCheckbox = this.cyberwareSubtypeCheckboxTargets.find((cb) => cb.value === "cosmetic")
      const advancedCheckbox = this.cyberwareSubtypeCheckboxTargets.find((cb) => cb.value === "advanced")
      if (cosmeticCheckbox && advancedCheckbox) {
        if (cosmeticCheckbox.checked && advancedCheckbox.checked) {
          cosmeticCheckbox.checked = false
        }
        cosmeticCheckbox.disabled = advancedCheckbox.checked
        advancedCheckbox.disabled = cosmeticCheckbox.checked
      }
    }

    const activeSubtypes = isCyberware
      ? this.cyberwareSubtypeCheckboxTargets.filter((cb) => cb.checked).map((cb) => cb.value)
      : []

    const showAdvanced = isCyberware && activeSubtypes.includes("advanced")
    if (this.hasAdvancedPanelTarget) {
      this.#togglePanel(this.advancedPanelTarget, showAdvanced)
      if (showAdvanced) {
        if (this.hasCtlCostInputTarget) {
          const parsed = parseInt(this.ctlCostInputTarget.value, 10)
          this.#setStepperInput(this.ctlCostInputTarget, Number.isNaN(parsed) ? 1 : parsed)
        }
        this.syncCtlCost()
        const modifierAttrs = ["agility", "body", "control"]
        modifierAttrs.forEach((attr) => this.#syncAttributeModifierFor(attr))
      }
    }

    const showDie = selected === "weapon" || selected === "hack" || (isCyberware && activeSubtypes.includes("weapon"))
    const showDualWield = showDie && selected !== "hack"
    if (this.hasDiePanelTarget) {
      // Toggle diePanel before dualWieldWrapper so Hack disables dual-wield without hiding the die.
      this.#togglePanel(this.diePanelTarget, showDie)
      if (this.hasDualWieldWrapperTarget) {
        this.#togglePanel(this.dualWieldWrapperTarget, showDualWield)
      }
      if (showDie) this.syncDieDisplay()
    }

    const showProtection = selected === "protection" || (isCyberware && activeSubtypes.includes("protection"))
    if (this.hasProtectionPanelTarget) {
      this.#togglePanel(this.protectionPanelTarget, showProtection)
      if (showProtection) this.#syncProtectionPanels()
    }

    const showTrigger = isCyberware && activeSubtypes.includes("trigger")
    if (this.hasTriggerPanelTarget) {
      this.#togglePanel(this.triggerPanelTarget, showTrigger)
    }

    const showConsumable = selected === "consumable"
    if (this.hasConsumablePanelTarget) {
      this.#togglePanel(this.consumablePanelTarget, showConsumable)
    }
  }

  #dualWieldActive() {
    if (!this.hasDualWieldToggleTarget) return false
    if (this.dualWieldToggleTarget.disabled) return false
    if (this.hasDualWieldWrapperTarget && this.dualWieldWrapperTarget.classList.contains("hidden")) return false

    return this.dualWieldToggleTarget.checked
  }

  #syncProtectionPanels() {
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
      const targets = this.#defenseTargets(type)
      const active = checkedTypes.includes(type)

      if (targets.hasPanel) {
        this.#togglePanel(targets.panel, active)
      }

      if (active) {
        const raw = targets.hasOptionInput ? targets.optionInput.value : ""
        const { value, bonus } = raw ? this.#parseProtectionOption(raw) : { value: 1, bonus: false }
        this.#applyDefense(type, value, bonus)
      } else if (targets.hasOptionInput) {
        // Clear rather than disable optionInput so Rails clears removed Armor/Buffer on edit.
        targets.optionInput.value = ""
      }
    })
  }

  #syncDefense(type) {
    const targets = this.#defenseTargets(type)
    const rawValue = targets.hasValueInput ? targets.valueInput.value : "1"
    const value = Math.min(3, Math.max(1, parseInt(rawValue, 10) || 1))
    const bonus = targets.hasBonusToggle ? targets.bonusToggle.checked : false
    this.#applyDefense(type, value, bonus)
  }

  #applyDefense(type, value, bonus) {
    const targets = this.#defenseTargets(type)
    const clamped = Math.min(3, Math.max(1, parseInt(value, 10) || 1))
    const formatted = bonus ? `+${clamped}` : String(clamped)

    if (targets.hasOptionInput) {
      targets.optionInput.value = formatted
    }
    if (targets.hasValueInput) {
      this.#setStepperInput(targets.valueInput, clamped)
    }
    if (targets.hasBonusToggle) {
      targets.bonusToggle.checked = Boolean(bonus)
    }
    if (targets.hasDisplay) {
      targets.display.textContent = `${formatted} ${targets.label}`
    }
  }

  #defenseTargets(type) {
    if (type === "buffer") {
      return {
        label: "Buffer",
        hasPanel: this.hasBufferPanelTarget,
        panel: this.hasBufferPanelTarget ? this.bufferPanelTarget : null,
        hasOptionInput: this.hasBufferOptionInputTarget,
        optionInput: this.hasBufferOptionInputTarget ? this.bufferOptionInputTarget : null,
        hasValueInput: this.hasBufferValueInputTarget,
        valueInput: this.hasBufferValueInputTarget ? this.bufferValueInputTarget : null,
        hasDisplay: this.hasBufferDisplayTarget,
        display: this.hasBufferDisplayTarget ? this.bufferDisplayTarget : null,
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
      hasValueInput: this.hasArmorValueInputTarget,
      valueInput: this.hasArmorValueInputTarget ? this.armorValueInputTarget : null,
      hasDisplay: this.hasArmorDisplayTarget,
      display: this.hasArmorDisplayTarget ? this.armorDisplayTarget : null,
      hasBonusToggle: this.hasArmorBonusToggleTarget,
      bonusToggle: this.hasArmorBonusToggleTarget ? this.armorBonusToggleTarget : null
    }
  }

  #parseProtectionOption(raw) {
    const str = String(raw || "").trim()
    const bonus = str.startsWith("+")
    const num = parseInt(str.replace("+", ""), 10)
    const value = Number.isNaN(num) ? 1 : Math.min(3, Math.max(1, num))
    return { value, bonus }
  }

  #setStepperInput(input, value) {
    input.value = String(value)
    // Trigger stepper#sync so display and bounds update without re-emitting stepper:change.
    input.dispatchEvent(new Event("change"))
  }

  #applyCatalogAttributeModifiers(item) {
    const attrs = {
      agility: item.agility_modifier_option,
      body: item.body_modifier_option,
      control: item.control_modifier_option
    }

    Object.entries(attrs).forEach(([attr, rawOption]) => {
      const deltaToggle = this.modifierToggleTargets.find(
        (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "delta"
      )
      const setToggle = this.modifierToggleTargets.find(
        (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "set"
      )
      const deltaValueInput = this.modifierValueInputTargets.find(
        (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "delta"
      )
      const setValueInput = this.modifierValueInputTargets.find(
        (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "set"
      )
      if (!deltaToggle || !setToggle || !deltaValueInput || !setValueInput) return

      if (!rawOption) {
        deltaToggle.checked = false
        setToggle.checked = false
        this.#setStepperInput(deltaValueInput, 1)
        this.#setStepperInput(setValueInput, 10)
      } else if (String(rawOption).startsWith("=")) {
        const val = parseInt(String(rawOption).slice(1), 10)
        deltaToggle.checked = false
        setToggle.checked = true
        this.#setStepperInput(deltaValueInput, 1)
        this.#setStepperInput(setValueInput, Number.isNaN(val) ? 10 : Math.min(30, Math.max(1, val)))
      } else {
        const val = parseInt(rawOption, 10)
        deltaToggle.checked = true
        setToggle.checked = false
        this.#setStepperInput(deltaValueInput, Number.isNaN(val) || val === 0 ? 1 : val)
        this.#setStepperInput(setValueInput, 10)
      }

      this.#syncAttributeModifierFor(attr)
    })
  }

  #syncAttributeModifierFor(attr) {
    const optionInput = this.modifierOptionInputTargets.find((el) => el.dataset.modifierAttr === attr)
    const deltaToggle = this.modifierToggleTargets.find(
      (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "delta"
    )
    const setToggle = this.modifierToggleTargets.find(
      (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "set"
    )
    const deltaPanel = this.modifierStepperPanelTargets.find(
      (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "delta"
    )
    const setPanel = this.modifierStepperPanelTargets.find(
      (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "set"
    )
    const deltaValueInput = this.modifierValueInputTargets.find(
      (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "delta"
    )
    const setValueInput = this.modifierValueInputTargets.find(
      (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "set"
    )
    const deltaDisplay = this.modifierDisplayTargets.find(
      (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "delta"
    )
    const setDisplay = this.modifierDisplayTargets.find(
      (el) => el.dataset.modifierAttr === attr && el.dataset.modifierKind === "set"
    )
    if (!optionInput || !deltaToggle || !setToggle || !deltaPanel || !setPanel || !deltaValueInput || !setValueInput) {
      return
    }

    if (deltaToggle.checked && setToggle.checked) {
      deltaToggle.checked = false
    }

    const panelVisible = this.hasAdvancedPanelTarget && !this.advancedPanelTarget.classList.contains("hidden")
    if (panelVisible) {
      setToggle.disabled = deltaToggle.checked
      deltaToggle.disabled = setToggle.checked
    }

    this.#togglePanel(deltaPanel, panelVisible && deltaToggle.checked)
    this.#togglePanel(setPanel, panelVisible && setToggle.checked)

    const shortLabels = { agility: "AGL", body: "BOD", control: "CTL" }
    const shortLabel = shortLabels[attr] || attr.toUpperCase()

    if (deltaToggle.checked) {
      const parsed = parseInt(deltaValueInput.value, 10)
      const val = Number.isNaN(parsed) || parsed === 0 ? 1 : Math.min(18, Math.max(-18, parsed))
      const signed = val > 0 ? `+${val}` : String(val)
      if (deltaDisplay) deltaDisplay.textContent = `${signed} ${shortLabel}`
      optionInput.value = signed
    } else if (setToggle.checked) {
      const parsed = parseInt(setValueInput.value, 10)
      const val = Number.isNaN(parsed) ? 10 : Math.min(30, Math.max(1, parsed))
      if (setDisplay) setDisplay.textContent = `${val} ${shortLabel}`
      optionInput.value = `=${val}`
    } else {
      optionInput.value = ""
    }
  }

  #togglePanel(panel, active) {
    panel.classList.toggle("hidden", !active)
    panel.querySelectorAll("input, select, textarea").forEach((el) => {
      el.disabled = !active
    })
  }
}
