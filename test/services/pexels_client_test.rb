require "test_helper"

class PexelsClientTest < ActiveSupport::TestCase
  def build_client(stubs)
    connection = Faraday.new do |f|
      f.request :json
      f.response :json
      f.response :raise_error
      f.adapter :test, stubs
    end
    PexelsClient.new(connection: connection)
  end

  test "parses photos and skips videos in the collection response" do
    body = {
      "media" => [
        {
          "type" => "Photo",
          "id" => 1,
          "url" => "https://www.pexels.com/photo/1",
          "photographer" => "Alice",
          "alt" => "A cat in a box",
          "src" => {
            "medium" => "https://img/medium-1.jpg",
            "large" => "https://img/large-1.jpg"
          }
        },
        {
          "type" => "Video",
          "id" => 2
        },
        {
          "type" => "Photo",
          "id" => 3,
          "url" => "https://www.pexels.com/photo/3",
          "photographer" => "Bob",
          "alt" => "",
          "src" => {
            "medium" => "https://img/medium-3.jpg",
            "large" => "https://img/large-3.jpg"
          }
        }
      ]
    }

    stubs = Faraday::Adapter::Test::Stubs.new
    stubs.get("collections/abc123") do |env|
      assert_equal "photos", env.params["type"]
      [ 200, { "Content-Type" => "application/json" }, body ]
    end

    photos = build_client(stubs).collection_photos("abc123")

    assert_equal 2, photos.size
    assert_equal [ "Alice", "Bob" ], photos.map(&:photographer)
    assert_equal "https://img/medium-1.jpg", photos.first.thumbnail_url
    assert_equal "Photo by Bob", photos.last.alt, "falls back when API returns blank alt"
    stubs.verify_stubbed_calls
  end

  test "raises NotFoundError on a 404 response" do
    stubs = Faraday::Adapter::Test::Stubs.new
    stubs.get("collections/missing") { [ 404, {}, "" ] }

    error = assert_raises(PexelsClient::NotFoundError) do
      build_client(stubs).collection_photos("missing")
    end
    assert_includes error.message, "missing"
  end

  test "raises UnauthorizedError on a 401 response" do
    stubs = Faraday::Adapter::Test::Stubs.new
    stubs.get("collections/abc") { [ 401, {}, "" ] }

    assert_raises(PexelsClient::UnauthorizedError) do
      build_client(stubs).collection_photos("abc")
    end
  end

  test "raises MissingApiKeyError when constructed without a key or connection" do
    assert_raises(PexelsClient::MissingApiKeyError) do
      PexelsClient.new(api_key: nil)
    end
  end

  test "wraps unexpected Faraday errors as PexelsClient::Error" do
    stubs = Faraday::Adapter::Test::Stubs.new
    stubs.get("collections/boom") { [ 500, {}, "" ] }

    assert_raises(PexelsClient::Error) do
      build_client(stubs).collection_photos("boom")
    end
  end
end
