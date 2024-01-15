# frozen_string_literal: true

FactoryBot.define do
  factory :user, class: "Users::User" do
    sequence(:email) { |n| "user#{n}@example.com" }
    name { Faker::Name.name }
    password { "password123" }
  end
end
