# frozen_string_literal: true

# Configure autoloading for domain-first folder structure.
#
# Rails expects app/models, app/controllers, etc.
# We use app/domains/reports, app/domains/audits, etc.
#
# This initializer tells Zeitwerk to autoload from our domain directories.
#
Rails.application.config.to_prepare do
  Rails.autoloaders.main.tap do |loader|
    # Each domain directory is a namespace
    %w[reports organizations users audits].each do |domain|
      domain_path = Rails.root.join("app/domains/#{domain}")
      loader.push_dir(domain_path, namespace: domain.classify.constantize)
    end
  end
end
