class ArticlesController < ApplicationController
  include Pagy::Backend

  def index
    if params[:q].present?
      es_results = Article.es_search(params[:q], page: params[:page], per_page: 10)
      @pagy = Pagy.new(count: es_results.results.total, page: params[:page], items: 10)
      # Lấy về ActiveRecord để hiển thị/authorize
      @articles = es_results.records.to_a
      @highlights = es_results.response["hits"]["hits"].map { |h| [h['_id'].to_i, h['highlight']] }.to_h
    else
      @pagy, @articles = pagy(Article.order(published_at: :desc), items: 10)
      @highlights = {}
    end
  end
end
