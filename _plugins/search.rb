require "json"
require "nokogiri"

module Jekyll
  # Builds /search.json, which assets/js/search.js loads the first time search opens.
  # Posts, categories and tags are always in it. Pages need "search: true".
  class SearchIndexGenerator < Generator
    # Runs last, because jekyll-archives adds the categories and tags
    priority :lowest

    def generate(site)
      @site = site
      archives, pages = site.pages.partition { |page| page.is_a?(Archives::Archive) }

      entries = site.posts.docs.reverse.map { |post| post_entry(post) } +
        archives.map { |archive| entry(archive, type: archive.type, title: archive.title) } +
        pages.select { |page| page.data["search"] }.map { |page| page_entry(page) }

      site.pages << index(entries)
    end

    private

    attr_reader :site

    def post_entry(post)
      entry(
        post,
        type: "post",
        title: post.data["title"],
        excerpt: excerpt(post),
        categories: post.data["categories"],
        tags: post.data["tags"]
      )
    end

    def page_entry(page)
      entry(page, type: "page", title: page.data["title"], excerpt: page.data["excerpt"])
    end

    def entry(document, type:, title:, excerpt: "", categories: [], tags: [])
      {
        url: document.data["canonical_url"] || document.url.delete_suffix(".html"),
        type: type,
        title: plain_text(title),
        excerpt: plain_text(excerpt),
        categories: categories,
        tags: tags
      }
    end

    # Either from the front matter, or the first paragraph, which still has to be rendered
    def excerpt(post)
      excerpt = post.data["excerpt"]
      excerpt.is_a?(Excerpt) ? excerpt.output : excerpt
    end

    # With curly quotes, like titles and introductions have on the page
    def plain_text(text)
      html = site.find_converter_instance(Converters::SmartyPants).convert(text.to_s)
      Nokogiri::HTML5.fragment(html).text.split.join(" ")
    end

    def index(entries)
      PageWithoutAFile.new(site, site.source, "", "search.json").tap do |page|
        page.content = JSON.generate(entries)
        page.data.merge!("layout" => nil, "render_with_liquid" => false, "sitemap" => false)
      end
    end
  end
end
