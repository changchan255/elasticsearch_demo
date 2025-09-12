require "elasticsearch"
require "elasticsearch/model"

Elasticsearch::Model.client = Elasticsearch::Client.new(
  url: ENV.fetch("ELASTICSEARCH_URL", "http://localhost:9200"),
  request_timeout: 5,
  retry_on_failure: true
)
