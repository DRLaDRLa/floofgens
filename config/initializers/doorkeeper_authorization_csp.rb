# frozen_string_literal: true

# The consent form POSTs to /oauth/authorize then 302s to the app's redirect_uri,
# and browsers enforce form-action across that redirect chain, so the consent page
# must allow that redirect target the global CSP would otherwise block. Only added once the
# pre-authorization validates, i.e. once the target is known to match a registered redirect_uri.
module DoorkeeperAuthorizationCsp
  module_function

  # CSP source for a redirect_uri: the origin for http(s), the bare scheme for native-app
  # schemes (com.example.app:/cb has no host, and browsers only match hosts on network schemes).
  def redirect_source(redirect_uri)
    # OOB never leaves the site (Doorkeeper shows the code on its own page).
    return if Doorkeeper::OAuth::Helpers::URIChecker.oob_uri?(redirect_uri.to_s)

    uri = URI.parse(redirect_uri.to_s)
    return if uri.scheme.blank?
    return "#{uri.scheme}:" unless uri.is_a?(URI::HTTP)
    return if uri.host.blank?

    port = ":#{uri.port}" unless uri.port == uri.default_port
    "#{uri.scheme}://#{uri.host}#{port}"
  rescue URI::InvalidURIError
    nil
  end
end

Rails.application.config.to_prepare do
  Doorkeeper::AuthorizationsController.class_eval do
    content_security_policy do |policy|
      if pre_auth.authorizable?
        source = DoorkeeperAuthorizationCsp.redirect_source(pre_auth.redirect_uri)
        policy.form_action(:self, source) if source
      end
    end
  end
end
