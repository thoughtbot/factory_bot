describe "calling methods on the model instance" do
  before do
    define_model("User", age: :integer, age_copy: :integer) do
      def age
        read_attribute(:age) || 18
      end
    end

    FactoryBot.define do
      factory :user do
        age_copy { age }
      end
    end
  end

  context "without the attribute being overridden" do
    it "returns the correct value from the instance" do
      expect(FactoryBot.build(:user).age_copy).to eq 18
    end

    it "returns nil during attributes_for" do
      expect(FactoryBot.attributes_for(:user)[:age_copy]).to be_nil
    end

    it "doesn't instantiate a record with attributes_for" do
      allow(User).to receive(:new)
      FactoryBot.attributes_for(:user)
      expect(User).to_not have_received(:new)
    end
  end

  context "with the attribute being overridden" do
    it "uses the overridden value" do
      expect(FactoryBot.build(:user, age_copy: nil).age_copy).to be_nil
    end

    it "uses the overridden value during attributes_for" do
      expect(FactoryBot.attributes_for(:user, age_copy: 25)[:age_copy]).to eq 25
    end
  end

  context "with the referenced attribute being overridden" do
    it "uses the overridden value" do
      expect(FactoryBot.build(:user, age: nil).age_copy).to be_nil
    end

    it "uses the overridden value during attributes_for" do
      expect(FactoryBot.attributes_for(:user, age: 25)[:age_copy]).to eq 25
    end
  end

  context "when calling model methods that also exist on NilClass" do
    before do
      define_model("Profile",
        label: :string,
        items: :string,
        as_hash: :string,
        is_present: :boolean,
        is_blank: :boolean) do
        def to_s
          "Profile"
        end

        def to_a
          ["Profile"]
        end

        def to_h
          {kind: "Profile"}
        end
      end

      FactoryBot.define do
        factory :profile do
          label { to_s }
          items { to_a }
          as_hash { to_h }
          is_present { present? }
          is_blank { blank? }
        end
      end
    end

    it "returns nil for each build class method during attributes_for instead of delegating to nil" do
      expect(FactoryBot.attributes_for(:profile)).to eq(
        label: nil,
        items: nil,
        as_hash: nil,
        is_present: nil,
        is_blank: nil
      )
    end

    it "raises NoMethodError during attributes_for for NilClass methods not defined on the build class" do
      define_class("PlainModel") do
        attr_accessor :items
      end

      FactoryBot.define do
        factory :plain_model do
          items { to_a }
        end
      end

      expect { FactoryBot.attributes_for(:plain_model) }.to raise_error(NoMethodError)
    end
  end
end
