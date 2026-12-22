# What a page may load, so text that slipped through as HTML can't run a script. Scripts come
# only from this app: files, or inline tags carrying the response's nonce. The feature flag
# console sends its own policy.
#
# There's no form-action rule: "Send on WhatsApp" forms redirect to wa.me, which redirects
# again to the WhatsApp app or site, and browsers apply that rule to every redirect.
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src     :self
    policy.base_uri        :self
    policy.connect_src     :self
    policy.font_src        :self, :data
    policy.frame_ancestors :self
    policy.img_src         :self, :data, :blob
    policy.object_src      :none
    policy.script_src      :self
    policy.style_src       :self, :unsafe_inline # Turbo and the text editors add styles
  end

  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[ script-src ]
end
