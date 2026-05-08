class StaticPagesController < ApplicationController
  def home
    @collection_id = params[:collection_id].to_s.strip.presence
    return if @collection_id.nil?

    @photos = PexelsClient.new.collection_photos(@collection_id)
  rescue PexelsClient::NotFoundError
    @error = %(Collection "#{@collection_id}" was not found. Make sure the ID is correct and the collection is public.)
  rescue PexelsClient::UnauthorizedError
    @error = "Pexels rejected the API key. Check config/credentials.yml.enc."
  rescue PexelsClient::MissingApiKeyError
    @error = "Pexels API key is not configured. Run `bin/rails credentials:edit` and add pexels.api_key."
  rescue PexelsClient::Error => e
    @error = "Could not fetch photos from Pexels: #{e.message}"
  end
end
