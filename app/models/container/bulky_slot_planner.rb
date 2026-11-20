class Container::BulkySlotPlanner
  Plan = Data.define(:bulky_slot, :reassignments)

  def initialize(container, desired_slot: nil, excluding: nil)
    @container = container
    @capacity = container.capacity
    @desired_slot = desired_slot.present? ? desired_slot.to_i : nil
    @excluding = excluding
    @excluded_ids = Array(excluding).compact.map(&:id)
  end

  def call
    return nil unless @container.has_space_for?(2, excluding: @excluding)

    existing = existing_items
    candidates = candidate_starts

    best_plan = nil
    best_score = nil

    candidates.each do |bulky_start|
      cost, placements = solve_existing(existing, bulky_start)
      next if cost.nil?

      distance = @desired_slot ? (bulky_start - ideal_start).abs : 0
      score = [ distance, cost, bulky_start ]

      if best_score.nil? || (score <=> best_score) < 0
        best_score = score
        reassignments = {}
        existing.each_with_index do |item, idx|
          reassignments[item] = placements[idx] if placements[idx] != item.slot_position
        end
        best_plan = Plan.new(bulky_slot: bulky_start, reassignments: reassignments)

        # Short-circuit on a perfect zero-distance, zero-displacement fit
        break if distance == 0 && cost == 0
      end
    end

    best_plan
  end

  private
    def ideal_start
      return 0 if @desired_slot.nil?

      [ @desired_slot, @capacity - 2 ].min.clamp(0, @capacity - 2)
    end

    def candidate_starts
      starts = (0..(@capacity - 2)).to_a
      return starts if @desired_slot.nil?

      starts.sort_by { |pos| [ (pos - ideal_start).abs, pos ] }
    end

    def existing_items
      scope = @container.items.active.slotted.order(:slot_position)
      scope = scope.where.not(id: @excluded_ids) if @excluded_ids.any?
      scope.to_a
    end

    # Minimum total displacement to place ordered `items` into `0...@capacity`
    # while leaving `[bulky_start, bulky_start + 1]` reserved.
    def solve_existing(items, bulky_start)
      n = items.size
      return [ 0, [] ] if n == 0

      blocked_a = bulky_start
      blocked_b = bulky_start + 1

      # dp[i][s] = min displacement for items[i...n] using slots >= s (nil = infeasible)
      dp = Array.new(n + 1) { Array.new(@capacity + 1) }
      take = Array.new(n) { Array.new(@capacity + 1, false) }

      (0..@capacity).each { |s| dp[n][s] = 0 }

      (n - 1).downto(0) do |i|
        item = items[i]
        size = item.slot_size
        orig = item.slot_position

        (@capacity - 1).downto(0) do |s|
          best = dp[i][s + 1]

          if s + size <= @capacity && !overlaps?(s, size, blocked_a, blocked_b)
            after = dp[i + 1][s + size]
            if after
              cand = (s - orig).abs + after
              if best.nil? || cand < best
                best = cand
                take[i][s] = true
              end
            end
          end

          dp[i][s] = best
        end
      end

      total_cost = dp[0][0]
      return [ nil, nil ] if total_cost.nil?

      placements = Array.new(n)
      s = 0
      n.times do |i|
        s += 1 while s < @capacity && !take[i][s]
        placements[i] = s
        s += items[i].slot_size
      end

      [ total_cost, placements ]
    end

    def overlaps?(start_pos, size, blocked_a, blocked_b)
      end_pos = start_pos + size - 1
      !(end_pos < blocked_a || start_pos > blocked_b)
    end
end
