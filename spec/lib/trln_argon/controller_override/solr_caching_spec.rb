require 'rails_helper'

RSpec.describe SolrCaching do
  subject(:instance) { test_class.new }

  let(:test_class) do
    Class.new do
      include SolrCaching

      def blacklight_config
        @blacklight_config ||= Blacklight::Configuration.new
      end
    end
  end

  describe '#deserialize_solr_response' do
    let(:response) do
      Blacklight::Solr::Response.new(
        { 'response' => { 'numFound' => 1 } },
        { 'q' => '*:*' },
        document_model: instance.blacklight_config.document_model,
        blacklight_config: instance.blacklight_config
      )
    end

    # rubocop:disable RSpec/MultipleExpectations
    it 'handles cached payloads with string keys' do
      cached = {
        'data' => response.to_hash,
        'request_params' => response.request_params.to_hash
      }

      deserialized = instance.send(:deserialize_solr_response, cached)

      expect(deserialized).to be_a(Blacklight::Solr::Response)
      expect(deserialized.to_hash.dig('response', 'numFound')).to eq(1)
      expect(deserialized.request_params['q']).to eq('*:*')
    end
    # rubocop:enable RSpec/MultipleExpectations

    it 'accepts an already-deserialized Solr response' do
      deserialized = instance.send(:deserialize_solr_response, response)

      expect(deserialized).to equal(response)
    end

    it 'returns nil for unsupported cached payloads' do
      expect(instance.send(:deserialize_solr_response, ['2026-12-02'])).to be_nil
    end
  end
end
