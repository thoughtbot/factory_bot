describe "#add_attribute" do
  it "assigns attributes for reserved words on .build" do
    define_model("Post", title: :string, sequence: :string, new: :boolean)

    FactoryBot.define do
      factory :post do
        add_attribute(:title) { "Title" }
        add_attribute(:sequence) { "Sequence" }
        add_attribute(:new) { true }
      end
    end

    post = FactoryBot.build(:post)

    expect(post.title).to eq "Title"
    expect(post.sequence).to eq "Sequence"
    expect(post.new).to eq true
  end

  it "assigns attributes for reserved words on .attributes_for" do
    define_model("Post", title: :string, sequence: :string, new: :boolean)

    FactoryBot.define do
      factory :post do
        add_attribute(:title) { "Title" }
        add_attribute(:sequence) { "Sequence" }
        add_attribute(:new) { true }
      end
    end

    post = FactoryBot.attributes_for(:post)

    expect(post[:title]).to eq "Title"
    expect(post[:sequence]).to eq "Sequence"
    expect(post[:new]).to eq true
  end

  it "assigns attributes and overrides named after Evaluator methods" do
    define_class("Deployment") do
      attr_accessor :instance, :association, :increment_sequence, :label
      attr_writer :inspect, :send

      def inspect_value
        @inspect
      end

      def send_value
        @send
      end
    end

    FactoryBot.define do
      factory :deployment do
        instance { "prod-1" }
        inspect { "passed" }
        add_attribute(:association) { "cluster-a" }
        add_attribute(:send) { "immediate" }
        increment_sequence { true }
        label { "#{instance}:#{inspect}:#{association}:#{send}:#{increment_sequence}" }
      end
    end

    deployment = FactoryBot.build(:deployment)
    expect(deployment.instance).to eq "prod-1"
    expect(deployment.inspect_value).to eq "passed"
    expect(deployment.association).to eq "cluster-a"
    expect(deployment.send_value).to eq "immediate"
    expect(deployment.increment_sequence).to eq true
    expect(deployment.label).to eq "prod-1:passed:cluster-a:immediate:true"

    attrs = FactoryBot.attributes_for(:deployment)
    expect(attrs).to eq(
      instance: "prod-1",
      inspect: "passed",
      association: "cluster-a",
      send: "immediate",
      increment_sequence: true,
      label: "prod-1:passed:cluster-a:immediate:true"
    )

    overridden = FactoryBot.build(:deployment, instance: "staging-2", inspect: "skipped", association: "cluster-b")
    expect(overridden.instance).to eq "staging-2"
    expect(overridden.inspect_value).to eq "skipped"
    expect(overridden.association).to eq "cluster-b"
    expect(overridden.label).to eq "staging-2:skipped:cluster-b:immediate:true"
  end

  it "allows Evaluator-named overrides on factories that do not declare those attributes" do
    define_class("Server") do
      attr_accessor :instance, :association, :increment_sequence
      attr_writer :inspect, :send

      def inspect_value
        @inspect
      end

      def send_value
        @send
      end
    end

    FactoryBot.define do
      factory :server
    end

    server = FactoryBot.build(
      :server,
      instance: "i-123",
      inspect: "ok",
      association: "vpc-1",
      send: "async",
      increment_sequence: false
    )

    expect(server.instance).to eq "i-123"
    expect(server.inspect_value).to eq "ok"
    expect(server.association).to eq "vpc-1"
    expect(server.send_value).to eq "async"
    expect(server.increment_sequence).to eq false

    attrs = FactoryBot.attributes_for(
      :server,
      instance: "i-123",
      inspect: "ok",
      association: "vpc-1",
      send: "async",
      public_send: "direct",
      nil?: true,
      respond_to?: true,
      increment_sequence: false
    )

    expect(attrs).to eq(
      instance: "i-123",
      inspect: "ok",
      association: "vpc-1",
      send: "async",
      public_send: "direct",
      nil?: true,
      respond_to?: true,
      increment_sequence: false
    )
  end

  it "reads Evaluator-named attributes inside initialize_with without assigning them twice" do
    define_class("Deployment") do
      attr_reader :instance, :inspect_value

      def initialize(instance:, inspect:)
        @instance = instance
        @inspect_value = inspect
      end
    end

    FactoryBot.define do
      factory :deployment do
        instance { "prod-1" }
        inspect { "passed" }
        initialize_with { new(instance: instance, inspect: inspect) }
      end
    end

    deployment = FactoryBot.build(:deployment)
    expect(deployment.instance).to eq "prod-1"
    expect(deployment.inspect_value).to eq "passed"
  end

  it "still resolves association and inline sequence helpers alongside attributes of the same name" do
    define_class("Author") do
      attr_accessor :name
    end

    define_class("Membership") do
      attr_accessor :author, :association, :code, :increment_sequence
    end

    FactoryBot.define do
      factory :author do
        name { "Ada" }
      end

      factory :membership do
        author
        sequence(:code) { |n| "code-#{n}" }
        add_attribute(:association) { "ACM" }
        increment_sequence { true }
      end
    end

    membership = FactoryBot.build(:membership)
    expect(membership.author).to be_an(Author)
    expect(membership.author.name).to eq "Ada"
    expect(membership.association).to eq "ACM"
    expect(membership.code).to eq "code-1"
    expect(membership.increment_sequence).to eq true
  end
end
