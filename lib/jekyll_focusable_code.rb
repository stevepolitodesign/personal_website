require "nokogiri"

module Jekyll
  # Long lines of code and wide tables scroll sideways, and without a mouse you can
  # only scroll something you can focus. Prism does this too, but only for code with
  # a language.
  class FocusableCode
    def initialize(jekyll_document)
      @jekyll_document = jekyll_document
    end

    def make_focusable
      doc = Nokogiri::HTML(jekyll_document.output)

      doc.css("main pre:not([tabindex]), main table:not([tabindex])").each { |element| element["tabindex"] = "0" }

      jekyll_document.output = doc.to_html
    end

    private

    attr_reader :jekyll_document
  end
end
