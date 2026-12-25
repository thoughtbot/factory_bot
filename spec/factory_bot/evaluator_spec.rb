describe FactoryBot::Evaluator do
  def build_compiled(build_class, attributes = {})
    FactoryBot::CompiledFactory.new(
      build_class: build_class,
      attributes: attributes,
      callbacks: [],
      constructor: -> { new },
      to_create: ->(instance) { instance.save! }
    )
  end

  def dynamic(name, transient = false, &block)
    FactoryBot::Attribute::Dynamic.new(name, transient, block)
  end

  describe "#respond_to?" do
    it "returns true for declared attributes, transient attributes, and overrides as symbols or strings" do
      model = define_class("User")
      compiled = build_compiled(model, {
        name: dynamic(:name) { "Ada" },
        secret: dynamic(:secret, true) { "hidden" }
      })
      evaluator = described_class.new(compiled, FactoryBot::Strategy::Build.new, {role: "admin"})

      [:name, "name", :secret, "secret", :role, "role"].each do |attr|
        expect(evaluator.respond_to?(attr)).to be true
      end

      [:unknown, "unknown"].each do |attr|
        expect(evaluator.respond_to?(attr)).to be false
      end
    end

    it "returns true for Evaluator's own public methods and respects include_private" do
      model = define_class("User")
      compiled = build_compiled(model)
      evaluator = described_class.new(compiled, FactoryBot::Strategy::Build.new)

      [:instance, "instance", :association, :inspect, :nil?, :send, :public_send, :respond_to?].each do |method_name|
        expect(evaluator.respond_to?(method_name)).to be true
      end

      expect(evaluator.respond_to?(:respond_to_missing?)).to be false
      expect(evaluator.respond_to?(:respond_to_missing?, true)).to be true
      expect { evaluator.respond_to?(123) }.to raise_error(TypeError)
    end

    it "only reports constructor helpers new and attributes while constructing" do
      model = define_class("User")
      compiled = build_compiled(model)
      evaluator = described_class.new(compiled, FactoryBot::Strategy::Build.new)

      expect(evaluator.respond_to?(:new)).to be false
      expect(evaluator.respond_to?(:attributes)).to be false

      during_construct = evaluator.__construct__([]) do
        [respond_to?(:new), respond_to?(:attributes)]
      end

      expect(during_construct).to eq [true, true]
    end

    it "reports build class methods in hash mode and ignores NilClass methods" do
      model = define_class("User") do
        def greeting
          "hello"
        end
      end
      compiled = build_compiled(model)
      evaluator = described_class.new(compiled, FactoryBot::Strategy::AttributesFor.new)
      evaluator.__hash_mode__!

      [:greeting, "greeting"].each do |method_name|
        expect(evaluator.respond_to?(method_name)).to be true
      end

      expect(evaluator.respond_to?(:to_a)).to be false
    end

    it "does not delegate to nil before an instance is assigned" do
      model = define_class("User")
      compiled = build_compiled(model)
      evaluator = described_class.new(compiled, FactoryBot::Strategy::Build.new)

      expect(evaluator.respond_to?(:to_a)).to be false
      expect { evaluator.to_a }.to raise_error(NoMethodError)
    end
  end

  describe "#attributes" do
    it "forwards arguments to the instance outside initialize_with" do
      model = define_class("User") do
        def attributes(only:)
          {only: only}
        end
      end
      compiled = build_compiled(model)
      evaluator = described_class.new(compiled, FactoryBot::Strategy::Build.new)
      evaluator.instance = model.new

      expect(evaluator.attributes(only: :name)).to eq(only: :name)
    end
  end

  describe "#send and #public_send" do
    it "preserves positional hash and keyword arguments when forwarding" do
      model = define_class("User") do
        def take_hash(hash)
          [:hash, hash]
        end

        def take_kwargs(name:)
          [:kwargs, name]
        end
      end
      compiled = build_compiled(model)
      evaluator = described_class.new(compiled, FactoryBot::Strategy::Build.new)
      evaluator.instance = model.new

      expect(evaluator.send(:take_hash, {a: 1})).to eq [:hash, {a: 1}]
      expect(evaluator.public_send(:take_hash, {a: 1})).to eq [:hash, {a: 1}]
      expect(evaluator.send(:take_kwargs, name: "Ada")).to eq [:kwargs, "Ada"]
      expect(evaluator.public_send(:take_kwargs, name: "Ada")).to eq [:kwargs, "Ada"]
    end
  end

  describe "zero-argument error behavior when no shadowing attribute exists" do
    it "raises ArgumentError for association, increment_sequence, respond_to?, send, and public_send" do
      model = define_class("User")
      compiled = build_compiled(model)
      evaluator = described_class.new(compiled, FactoryBot::Strategy::Build.new)

      expect { evaluator.association }.to raise_error(ArgumentError)
      expect { evaluator.increment_sequence }.to raise_error(ArgumentError)
      expect { evaluator.respond_to? }.to raise_error(ArgumentError)
      expect { evaluator.send }.to raise_error(ArgumentError)
      expect { evaluator.public_send }.to raise_error(ArgumentError)
    end

    it "propagates errors raised by a dynamic increment_sequence attribute" do
      model = define_class("User")
      compiled = build_compiled(model, {
        increment_sequence: dynamic(:increment_sequence) { raise "boom" }
      })
      evaluator = described_class.new(compiled, FactoryBot::Strategy::Build.new)

      expect { evaluator.increment_sequence }.to raise_error(RuntimeError, "boom")
    end
  end
end
