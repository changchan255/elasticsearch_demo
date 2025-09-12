class SearchController < ApplicationController
  # GET /search
  def index
    results = Article.search(
      query:          params[:query],
      filter_by_date: params[:filter_by_date],
      sort_by:        params[:sort_by],
      sort_order:     params[:sort_order]
    )

    # Map highlight theo _id
    hits        = results.response["hits"]["hits"]
    hl_by_id    = hits.to_h { |h| [h["_id"].to_i, h["highlight"]] }

    @articles   = results.records.to_a
    @highlights = hl_by_id
  rescue => e
    Rails.logger.error("[Search#index] #{e.class}: #{e.message}")
    @articles   = []
    @highlights = {}
    flash.now[:alert] = "Tìm kiếm đang gặp sự cố. Vui lòng thử lại sau."
  end

  # GET /search/suggest?q=...
  def suggest
    q = params[:q].to_s.strip
    if q.blank?
      render json: { suggestions: [] } and return
    end

    suggestions = Article.suggest(q, size: 8, fuzziness: "AUTO")
    render json: { suggestions: suggestions }
  rescue => e
    Rails.logger.error("[Search#suggest] #{e.class}: #{e.message}")
    render json: { suggestions: [] }
  end
end
