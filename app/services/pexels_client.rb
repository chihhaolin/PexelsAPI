class PexelsClient
  BASE_URL = "https://api.pexels.com/v1/".freeze
  DEFAULT_PER_PAGE = 30

  class Error < StandardError; end
  class MissingApiKeyError < Error; end
  class NotFoundError < Error; end
  class UnauthorizedError < Error; end

  Photo = Data.define(:id, :photographer, :alt, :thumbnail_url, :large_url, :pexels_url)

  def initialize(api_key: self.class.default_api_key, connection: nil)
    if connection.nil? && api_key.blank?
      raise MissingApiKeyError, "Pexels API key is not configured"
    end

    @connection = connection || build_connection(api_key)
  end

  def collection_photos(collection_id, per_page: DEFAULT_PER_PAGE)
    response = @connection.get(
      "collections/#{collection_id}",
      { per_page: per_page, type: "photos" }
    )
    parse_photos(response.body)
  rescue Faraday::ResourceNotFound
    raise NotFoundError, %(Collection "#{collection_id}" was not found or is private)
  rescue Faraday::UnauthorizedError
    raise UnauthorizedError, "Pexels rejected the API key"
  rescue Faraday::Error => e
    raise Error, "Pexels API request failed: #{e.message}"
  end

  def self.default_api_key
    Rails.application.credentials.dig(:pexels, :api_key)
  end

  private

  def build_connection(api_key)
    Faraday.new(url: BASE_URL) do |f|
      f.headers["Authorization"] = api_key
      f.request :json
      f.response :json
      f.response :raise_error
      f.adapter Faraday.default_adapter
    end
  end

  def parse_photos(body)
    Array(body && body["media"])
      .select { |m| m["type"] == "Photo" }
      .map { |m| build_photo(m) }
  end

  def build_photo(media)
    Photo.new(
      id: media["id"],
      photographer: media["photographer"],
      alt: media["alt"].presence || "Photo by #{media['photographer']}",
      thumbnail_url: media.dig("src", "medium"),
      large_url: media.dig("src", "large"),
      pexels_url: media["url"]
    )
  end
end
