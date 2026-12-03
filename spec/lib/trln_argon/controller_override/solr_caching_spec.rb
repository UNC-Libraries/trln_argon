require 'rails_helper'

RSpec.describe SolrCaching do
  subject(:instance) { test_class.new }

  let(:test_class) do
    Class.new do
      include SolrCaching

      def blacklight_config
        @blacklight_config ||= Blacklight::Configuration.new
      end

      attr_accessor :search_service, :request, :advanced_search_form_data

      # cached_catalog_index delegates format rendering to the controller's
      # respond_to method. This test class has no formats to render.
      def respond_to(*)
        nil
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

  describe '#cached_catalog_index' do
    let(:cache_key) { 'solr-caching-spec/catalog' }
    let(:response) do
      Blacklight::Solr::Response.new(
        { 'response' => { 'numFound' => 1 } },
        { 'q' => '*:*' },
        document_model: instance.blacklight_config.document_model,
        blacklight_config: instance.blacklight_config
      )
    end
    let(:search_service) { instance_double('SearchService') }

    before do
      allow(instance).to receive(:cache_key).with('cached_catalog_index').and_return(cache_key)
      allow(instance).to receive(:solr_cache_exp_time).and_return(5.minutes)
      instance.search_service = search_service
      allow(search_service).to receive(:search_results).and_return(response)
      allow(instance).to receive(:log_cache_state)
      allow(Rails.configuration.action_controller).to receive(:perform_caching).and_return(true)
      Rails.cache.write(cache_key, { invalid: true }, expires_in: 5.minutes)
    end

    after { Rails.cache.delete(cache_key) }

    it 'replaces an invalid cached response' do
      instance.cached_catalog_index

      expect(search_service).to have_received(:search_results)
      expect(Rails.cache.read(cache_key)).to eq(
        data: response.to_hash,
        request_params: response.request_params.to_hash
      )
    end
  end

  describe '#cached_advanced_index' do
    let(:cache_key) { 'solr-caching-spec/advanced' }
    let(:response) do
      Blacklight::Solr::Response.new(
        { 'response' => { 'numFound' => 1 } },
        { 'q' => '*:*' },
        document_model: instance.blacklight_config.document_model,
        blacklight_config: instance.blacklight_config
      )
    end

    before do
      instance.request = double(method: :get)
      allow(instance).to receive(:cache_key).with('cached_advanced_index').and_return(cache_key)
      allow(instance).to receive(:solr_cache_exp_time).and_return(5.minutes)
      instance.advanced_search_form_data = response
      allow(instance).to receive(:log_cache_state)
      allow(Rails.configuration.action_controller).to receive(:perform_caching).and_return(true)
      Rails.cache.write(cache_key, { invalid: true }, expires_in: 5.minutes)
    end

    after { Rails.cache.delete(cache_key) }

    it 'replaces an invalid cached response' do
      instance.cached_advanced_index

      expect(Rails.cache.read(cache_key)).to eq(
        data: response.to_hash,
        request_params: response.request_params.to_hash
      )
    end
  end
end
