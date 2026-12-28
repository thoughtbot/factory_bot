# Active Storage attachments

Suppose a Rails model named `Report` declares `has_one_attached :attachment`.
A [trait](../traits/summary.md) lets you attach a file only in tests that need
one. Give the attachment attribute a hash with a fresh IO object and a filename.

```ruby
require "stringio"

FactoryBot.define do
  factory :report do
    trait :with_attachment do
      attachment do
        {
          io: StringIO.new("Quarterly totals\n"),
          filename: "totals.txt",
          content_type: "text/plain"
        }
      end
    end
  end
end
```

`build` assigns the attachment in memory. Use `create` when the test needs to
download the stored file.

```ruby
build(:report).attachment.attached? # => false
build(:report, :with_attachment).attachment.attached? # => true

report = create(:report, :with_attachment)
report.attachment.download # => "Quarterly totals\n"
```

Keep `StringIO.new` inside the attribute block so each report gets its own
stream, even when you use `create_list`.
