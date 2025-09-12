class Article < ApplicationRecord
  include Elasticsearch::Model
  include Elasticsearch::Model::Callbacks

  # ---- Mapping/Settings
  settings index: {
    number_of_shards: 1,
    analysis: {
      normalizer: {
        lowercase_normalizer: { type: "custom", filter: ["lowercase", "asciifolding"] }
      }
    }
  } do
    mappings dynamic: false do
      # Trường title (đang dùng cho search & sort)
      indexes :title, type: :text, analyzer: :english do
        indexes :keyword, type: :keyword, ignore_above: 256, normalizer: :lowercase_normalizer
      end

      # Trường gợi ý dạng completion
      indexes :title_suggest, type: :completion,
        preserve_separators: true,
        preserve_position_increments: true,
        max_input_length: 100

      indexes :text,       type: :text,  analyzer: :english
      indexes :created_at, type: :date
    end
  end

  # Đưa dữ liệu vào index + feed cho suggester
  def as_indexed_json(_opts = {})
    {
      title: title,
      text: text,
      created_at: created_at,
      title_suggest: {
        input: [title].compact,
        weight: 10
      }
    }
  end

  ALLOWED_SORTS = {
    "created_at" => "created_at",
    "title"      => "title.keyword" # <-- sort theo keyword
  }.freeze

  # --- Search chính
  def self.search(params)
    q          = params[:query].to_s.strip
    date_str   = params[:filter_by_date].to_s.strip
    sort_param = params[:sort_by].to_s
    sort_order = %w[asc desc].include?(params[:sort_order]) ? params[:sort_order] : "desc"

    must   = []
    filter = []

    if q.present?
      must << {
        multi_match: {
          query: q,
          fields: %w[title^10 text],
          fuzziness: "AUTO"
        }
      }
    else
      must << { match_all: {} }
    end

    if date_str.present?
      filter << {
        range: {
          created_at: {
            gte: "#{date_str}||/d",
            lt:  "#{date_str}||/d+1d"
          }
        }
      }
    end

    sort_field = ALLOWED_SORTS.fetch(sort_param, "created_at")
    sort = [{ sort_field => { order: sort_order } }]

    body = {
      query: { bool: { must: must, filter: filter } },
      sort:  sort,
      highlight: {
        fields: {
          title: { number_of_fragments: 0 },
          text:  {}
        }
      }
    }

    __elasticsearch__.search(body)
  end

  # gợi ý ngay trong model (controller sẽ gọi)
  def self.suggest(q, size: 8, fuzziness: "AUTO")
    q = q.to_s.strip
    return [] if q.blank?

    resp = __elasticsearch__.client.search index: index_name, body: {
      suggest: {
        article_title_suggest: {
          text: q,
          completion: {
            field: "title_suggest",
            size: size,
            fuzzy: { fuzziness: fuzziness }
          }
        }
      }
    }

    (resp.dig("suggest", "article_title_suggest", 0, "options") || [])
      .map { |o| o["text"] }.uniq
  end
end



# curl -s 'http://localhost:9200/_cat/indices?v'

# results = Article.search(
#   query: {
#     match: { title: "Elasticsearch" }
#   }
# )

# results.each do |record|
#   puts "#{record.title} - score: #{record._score}"
# end

# Article.create!([
#   {
#     title: "Ruby on Rails Security Best Practices",
#     text:  "Protect your application from common web vulnerabilities.",
#     created_at: Time.zone.parse("2025-09-11 12:00")
#   }
# ])
