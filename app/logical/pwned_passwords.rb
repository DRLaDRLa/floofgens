# frozen_string_literal: true

# https://haveibeenpwned.com/API/v3#PwnedPasswords
module PwnedPasswords
  RANGE_URL = "https://api.pwnedpasswords.com/range/"

  # Fails open: an outage there must not block signups and password resets here.
  def self.include?(password)
    return false unless Danbooru.config.enable_pwned_password_check?

    digest = Digest::SHA1.hexdigest(password).upcase
    options = Danbooru.config.faraday_options.merge(request: { timeout: 2, open_timeout: 2 })
    resp = Faraday.new(options).get("#{RANGE_URL}#{digest[0, 5]}") do |req|
      req.headers["Add-Padding"] = "true"
    end
    unless resp.success?
      Rails.logger.warn("Pwned Passwords check failed: HTTP #{resp.status}")
      return false
    end

    # Padding rows have a count of 0.
    resp.body.match?(/^#{digest[5..]}:0*[1-9]/)
  rescue Faraday::Error => e
    Rails.logger.warn("Pwned Passwords check failed: #{e.class}")
    false
  end
end
