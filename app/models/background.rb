class Background < Data.define(:key, :name, :description, :starting_items)
  CONFIG_PATH = Rails.root.join("config/backgrounds.yml")

  def self.all
    @all ||= load_all
  end

  def self.reload!
    @all = load_all
  end

  def self.keys
    all.map(&:key).freeze
  end

  def self.find(key)
    all.find { |bg| bg.key == key.to_s }
  end

  def self.find!(key)
    find(key) || raise(KeyError, "Unknown background: #{key}")
  end

  def self.sample
    all.sample
  end

  def self.select_options
    all.map { |bg| [ bg.name, bg.key ] }
  end

  def self.descriptions_by_key
    all.each_with_object({}) { |bg, hash| hash[bg.key] = bg.description }
  end

  def self.load_all
    entries = YAML.safe_load_file(CONFIG_PATH) || []
    entries.map do |attrs|
      items = Array(attrs["starting_items"]).map do |entry|
        entry.is_a?(Hash) ? entry.transform_keys(&:to_s).freeze : entry.to_s
      end.freeze

      new(
        key: attrs.fetch("key").to_s,
        name: attrs.fetch("name").to_s,
        description: attrs.fetch("description").to_s,
        starting_items: items
      )
    end.freeze
  end
  private_class_method :load_all

  def starting_catalog_items
    starting_items.filter_map do |entry|
      catalog_key = entry.is_a?(Hash) ? entry["catalog_key"] : entry
      CatalogItem.find(catalog_key) if catalog_key.present?
    end
  end

  def to_form_payload
    {
      key: key,
      name: name,
      description: description,
      starting_items: starting_items
    }
  end
end
