require "test_helper"

class ContentSecurityPolicyTest < ActionDispatch::IntegrationTest
  test "inline scripts carry the nonce the policy allows, in the app and in Madmin" do
    get new_session_path
    assert_inline_scripts_allowed

    operator = users(:owner).tap { it.update!(platform_operator: true) }
    sign_in_as operator
    get madmin_users_path
    assert_response :success
    assert_inline_scripts_allowed
  end

  private
    def assert_inline_scripts_allowed
      policy = response.headers["content-security-policy"]
      nonce = policy[/script-src 'self' 'nonce-([^']+)'/, 1]
      assert nonce, policy
      assert_no_match(/script-src[^;]*unsafe/, policy)
      inline = css_select("script:not([src])")
      assert_predicate inline, :any?
      inline.each { |script| assert_equal nonce, script["nonce"], script.to_s.first(100) }
      assert_empty css_select("[onclick], [onchange], [onsubmit]")
    end
end
