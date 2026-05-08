require "test_helper"

class StaticPagesControllerTest < ActionDispatch::IntegrationTest
  class FakePexelsClient
    def initialize(photos: [], error: nil)
      @photos = photos
      @error = error
    end

    def collection_photos(_collection_id, **)
      raise @error if @error

      @photos
    end
  end

  def sample_photo
    PexelsClient::Photo.new(
      id: 42,
      photographer: "Ansel",
      alt: "A mountain at dawn",
      thumbnail_url: "https://img/medium.jpg",
      large_url: "https://img/large.jpg",
      pexels_url: "https://www.pexels.com/photo/42"
    )
  end

  test "GET / without a collection_id renders an empty form" do
    get root_path

    assert_response :success
    assert_select "form.pexels-form"
    assert_select "input[name='collection_id']"
    assert_select ".photo-grid", false
    assert_select ".pexels-error", false
  end

  test "GET / with a valid collection_id renders the photos" do
    fake = FakePexelsClient.new(photos: [ sample_photo ])

    stub_class_method(PexelsClient, :new, fake) do
      get root_path, params: { collection_id: "abc123" }
    end

    assert_response :success
    assert_select ".photo-grid li", 1
    assert_select "img[src='https://img/medium.jpg']"
    assert_select "figcaption", text: /Ansel/
    assert_select "input[name='collection_id'][value='abc123']"
  end

  test "GET / shows an error when the collection is not found" do
    fake = FakePexelsClient.new(error: PexelsClient::NotFoundError.new("missing"))

    stub_class_method(PexelsClient, :new, fake) do
      get root_path, params: { collection_id: "missing" }
    end

    assert_response :success
    assert_select ".pexels-error"
    assert_select ".photo-grid", false
  end

  test "GET / surfaces a missing-api-key error gracefully" do
    fake = FakePexelsClient.new(error: PexelsClient::MissingApiKeyError.new)

    stub_class_method(PexelsClient, :new, fake) do
      get root_path, params: { collection_id: "abc" }
    end

    assert_response :success
    assert_select ".pexels-error", text: /credentials/
  end

  test "GET / with an empty collection renders an empty-state message" do
    fake = FakePexelsClient.new(photos: [])

    stub_class_method(PexelsClient, :new, fake) do
      get root_path, params: { collection_id: "empty" }
    end

    assert_response :success
    assert_select ".pexels-empty"
  end
end
