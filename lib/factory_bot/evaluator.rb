module FactoryBot
  # Evaluates a compiled factory's attributes for one run. A BasicObject so
  # attribute names such as hash, display or method are not shadowed by Object.
  # @api private
  class Evaluator < ::BasicObject
    UNDEFINED = ::Object.new.freeze
    CONSTRUCTOR_METHODS = [:new, :attributes].freeze
    private_constant :UNDEFINED, :CONSTRUCTOR_METHODS

    attr_writer :instance

    def initialize(compiled, build_strategy, overrides = {})
      @compiled = compiled
      @build_strategy = build_strategy
      @overrides = overrides
      @memo = overrides.dup
      @instance = nil
      @hash_mode = false
      @constructing = false
      @evaluating = 0
      @read_in_constructor = []
    end

    def instance
      __attribute?(:instance) ? __read__(:instance) : @instance
    end

    def association(factory_name = UNDEFINED, *traits_and_overrides)
      if UNDEFINED.equal?(factory_name)
        return __read__(:association) if __attribute?(:association)

        ::Kernel.raise ::ArgumentError, "wrong number of arguments (given 0, expected 1+)"
      end

      overrides = traits_and_overrides.extract_options!
      strategy_override = overrides.fetch(:strategy) {
        ::FactoryBot.use_parent_strategy ? @build_strategy.to_sym : :create
      }

      traits_and_overrides += [overrides.except(:strategy)]

      runner = ::FactoryBot::FactoryRunner.new(factory_name, strategy_override, traits_and_overrides)
      @build_strategy.association(runner)
    end

    # Available inside initialize_with, where they shadow attributes of the same name.
    def new(...)
      __constructing__ ? @compiled.build_class.new(...) : method_missing(:new, ...)
    end

    def attributes(...)
      __constructing__ ? __attributes__(...) : method_missing(:attributes, ...)
    end

    def method_missing(name, ...)
      if __attribute?(name)
        __read__(name)
      elsif @hash_mode
        if @compiled.build_class&.method_defined?(name)
          nil
        else
          ::FactoryBot::SyntaxRunner.new.send(name, ...)
        end
      elsif !@instance.nil? && @instance.respond_to?(name)
        @instance.send(name, ...)
      else
        ::FactoryBot::SyntaxRunner.new.send(name, ...)
      end
    end

    def respond_to?(name = UNDEFINED, include_private = false)
      if UNDEFINED.equal?(name)
        return __read__(:respond_to?) if __attribute?(:respond_to?)

        ::Kernel.raise ::ArgumentError, "wrong number of arguments (given 0, expected 1..2)"
      end

      __defined_method?(name, include_private) || respond_to_missing?(name, include_private)
    end

    def respond_to_missing?(name, include_private = false)
      __attribute?(name) ||
        __instance_responds_to?(name) ||
        ::FactoryBot::SyntaxRunner.new.respond_to?(name, include_private)
    end

    def send(*args, **kwargs, &block)
      if args.empty? && kwargs.empty? && __attribute?(:send)
        __read__(:send)
      else
        __send__(*args, **kwargs, &block)
      end
    end

    def public_send(*args, **kwargs, &block)
      if args.empty? && kwargs.empty? && __attribute?(:public_send)
        __read__(:public_send)
      else
        __send__(*args, **kwargs, &block)
      end
    end

    def nil?
      __attribute?(:nil?) ? __read__(:nil?) : false
    end

    def inspect
      __attribute?(:inspect) ? __read__(:inspect) : "#<FactoryBot::Evaluator>"
    end

    def increment_sequence(sequence = UNDEFINED, scope: UNDEFINED)
      if UNDEFINED.equal?(sequence)
        return __read__(:increment_sequence) if UNDEFINED.equal?(scope) && __attribute?(:increment_sequence)

        ::Kernel.raise ::ArgumentError, "wrong number of arguments (given 0, expected 1)"
      end

      scope = self if UNDEFINED.equal?(scope)

      begin
        value = sequence.next(scope)

        ::Kernel.raise if value.respond_to?(:start_with?) && value.start_with?("#<FactoryBot::Declaration")

        value
      rescue
        ::Kernel.raise ::ArgumentError, "Sequence '#{sequence.uri_manager.first}' failed to " \
                                        "return a value. Perhaps it needs a scope to operate? (scope: <object>)"
      end
    end

    def __override_names__
      @overrides.keys
    end

    # Without an instance, as under attributes_for, build class methods answer nil.
    def __hash_mode__!
      @hash_mode = true
    end

    def __construct__(attribute_names, &constructor)
      @assignable_attribute_names = attribute_names
      @constructing = true
      instance_exec(&constructor)
    ensure
      @constructing = false
    end

    # Attributes read directly by initialize_with, which need no assignment afterwards.
    def __read_in_constructor__
      @read_in_constructor.uniq
    end

    def __read__(name)
      @read_in_constructor << name if __constructing__

      if @memo.key?(name)
        @memo[name]
      else
        @memo[name] = __evaluate__(@compiled.attributes.fetch(name))
      end
    end

    def __attribute?(name)
      key = name.to_sym
      @memo.key?(key) || @compiled.attributes.key?(key)
    end

    def __defined_method?(name, include_private)
      defined = if include_private
        ::FactoryBot::Evaluator.method_defined?(name) ||
          ::FactoryBot::Evaluator.private_method_defined?(name)
      else
        ::FactoryBot::Evaluator.public_method_defined?(name)
      end

      defined && (!CONSTRUCTOR_METHODS.include?(name.to_sym) || __constructing__)
    end

    def __instance_responds_to?(name)
      if @hash_mode
        !!@compiled.build_class&.method_defined?(name)
      else
        !@instance.nil? && @instance.respond_to?(name)
      end
    end

    def __constructing__
      @constructing && @evaluating.zero?
    end

    def __attributes__
      @assignable_attribute_names.each_with_object({}) do |name, result|
        result[name] = __read__(name)
      end
    end

    def __evaluate__(attribute)
      @evaluating += 1
      instance_exec(&attribute.to_proc)
    ensure
      @evaluating -= 1
    end
  end
end
