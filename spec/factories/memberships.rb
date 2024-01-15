# frozen_string_literal: true

FactoryBot.define do
  factory :membership, class: "Organizations::Membership" do
    user
    organization
    role { "member" }

    trait :admin do
      role { "admin" }
    end

    trait :owner do
      role { "owner" }
    end
  end
end
