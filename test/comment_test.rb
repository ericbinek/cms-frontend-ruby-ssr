require_relative "test_helper"

class CommentFrontendTest < Minitest::Test
  ENTITY = "Comment"
  BASE = "/comments"

  def setup
    @stack = FT.get_stack
    FT.reset_seed_cache
  end

  def test_get_list_renders_semantic_page
    FT.ensure_entity(@stack, ENTITY)
    r = FT.frontend_get(@stack, BASE)
    assert_equal 200, r["status"]
    assert_match(/<table\b/, r["body"])
    assert_match(/<caption>/, r["body"])
    assert_includes r["body"], ENTITY
  end

  def test_get_detail_returns_200_with_article_markup
    item_id = FT.ensure_entity(@stack, ENTITY)
    r = FT.frontend_get(@stack, BASE + "/" + item_id)
    assert_equal 200, r["status"]
    assert_match(/<article\b/, r["body"])
    assert_match(/<dl>/, r["body"])
    assert_includes r["body"], item_id
  end

  def test_write_routes_are_not_exposed
    item_id = FT.ensure_entity(@stack, ENTITY)
    [BASE + "/new", BASE + "/" + item_id + "/edit", BASE + "/" + item_id + "/delete"].each do |path|
      r = FT.frontend_get(@stack, path)
      refute_equal 200, r["status"], "#{path} should not be a live page"
      refute_match(/<form/, r["body"], "#{path} should not render a form")
    end
  end

  def test_get_detail_with_non_uuid_id_returns_400_with_alert
    r = FT.frontend_get(@stack, BASE + "/not-a-uuid")
    assert_equal 400, r["status"]
    assert_match(/role="alert"/, r["body"])
  end

  def test_get_detail_of_missing_id_renders_404_page
    r = FT.frontend_get(@stack, BASE + "/00000000-0000-0000-0000-000000000000")
    assert_equal 404, r["status"]
    assert_match(/role="alert"/, r["body"])
  end

  def test_navigation_includes_self_link_with_aria_current
    FT.ensure_entity(@stack, ENTITY)
    r = FT.frontend_get(@stack, BASE)
    assert_match(/aria-current="page"/, r["body"])
  end

  def test_list_view_paginates_with_previous_and_next_navigation
    FT.seed_with(@stack, ENTITY, {})
    FT.seed_with(@stack, ENTITY, {})
    FT.seed_with(@stack, ENTITY, {})
    first = FT.frontend_get(@stack, BASE + "?limit=2&offset=0")
    assert_equal 200, first["status"]
    assert_includes first["body"], 'rel="next"'
    assert_includes first["body"], "offset=2"
    refute_includes first["body"], 'rel="prev"'
    second = FT.frontend_get(@stack, BASE + "?limit=2&offset=2")
    assert_equal 200, second["status"]
    assert_includes second["body"], 'rel="prev"'
  end
end
