require "nokogiri"

module Jekyll
  # Adds the attributes that Prism would otherwise add in the browser, so a code
  # block already has its final size and background before it is highlighted.
  class CodeBlock
    def initialize(jekyll_document)
      @jekyll_document = jekyll_document
    end

    def prepare_code_blocks
      doc = Nokogiri::HTML(jekyll_document.output)

      doc.css("main pre > code[class*='language-']").each do |code|
        pre = code.parent
        pre.add_class("#{code["class"]} line-numbers")
        pre["tabindex"] = "0"
        # Prism's line numbers would turn this newline into an extra blank line
        code.content = code.content.chomp
      end

      jekyll_document.output = doc.to_html
    end

    private

    attr_reader :jekyll_document
  end
end
