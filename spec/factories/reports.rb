# frozen_string_literal: true

FactoryBot.define do
  factory :report, class: "Reports::Report" do
    title { Faker::Lorem.sentence }
    status { "draft" }
    content { "<p>#{Faker::Lorem.paragraphs(number: 3).join('</p><p>')}</p>" }

    transient do
      organizations { [] }
    end

    after(:create) do |report, evaluator|
      evaluator.organizations.each do |org|
        create(:report_ownership, report: report, organization: org)
      end
    end

    trait :draft do
      status { "draft" }
    end

    trait :submitted do
      status { "submitted" }
    end

    trait :approved do
      status { "approved" }
    end

    trait :archived do
      status { "archived" }
    end
  end

  factory :report_ownership, class: "Reports::ReportOwnership" do
    report
    organization
  end
end
