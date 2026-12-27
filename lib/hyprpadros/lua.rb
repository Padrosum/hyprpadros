# frozen_string_literal: true
require "open3"
require_relative "dosya"

module HyprPadros
  module Lua
    module_function

    # Ruby değerini Lua kaynağına çevirir.
    def kaynak(d, girinti = 0)
      bosluk = "    " * (girinti + 1)
      case d
      when nil then "nil"
      when true, false, Integer then d.to_s
      when Float then d == d.to_i ? format("%.1f", d) : d.round(6).to_s
      when String then metin(d)
      when Array then d.empty? ? "{}" : "{ #{d.map { |x| kaynak(x, girinti) }.join(", ")} }"
      when Hash
        return "{}" if d.empty?

        ic = d.map { |k, v| "#{bosluk}#{anahtar(k)} = #{kaynak(v, girinti + 1)}," }
        "{\n#{ic.join("\n")}\n#{"    " * girinti}}"
      else raise ArgumentError, "Lua'ya çevrilemiyor: #{d.class}"
      end
    end

    def metin(s)
      govde = s.gsub(/[\\"\n\r\0]/, "\\" => "\\\\", '"' => '\\"', "\n" => "\\n", "\r" => "\\r", "\0" => "\\0")
      "\"#{govde}\""
    end

    def anahtar(k) = k.to_s.match?(/\A[A-Za-z_]\w*\z/) ? k.to_s : "[#{metin(k.to_s)}]"

    # "decoration:blur:size" => 8 biçimini iç içe tabloya çevirir. Lua tarafında tire yerine alt çizgi kullanılır.
    def ic_ice(secenekler)
      secenekler.each_with_object({}) do |(yol, v), kok|
        *ust, son = yol.tr("-", "_").split(":")
        ust.reduce(kok) { |h, p| h[p] ||= {} }[son] = v
      end
    end

    # `return { anahtar = değer, ... }` dosyasını yorumlarına dokunmadan düzenler.
    # Dosya bu kalıpta değilse (içinde kod varsa) hata verir; tahmin yürütmez.
    class Tablo
      Girdi = Struct.new(:ad, :bas, :deger_bas, :son)

      def initialize(kaynak)
        @k = kaynak
        ayristir
      end

      attr_reader :girdiler

      def yaz(ad, deger)
        yeni = Lua.kaynak(deger)
        if (g = @girdiler.reverse.find { |x| x.ad == ad })
          @k = @k[0...g.deger_bas] + yeni + @k[g.son..]
        else
          son = @girdiler.last
          on = @k[0...@kapanis].rstrip
          virgul = son && !virgul_var?(son) ? "," : ""
          on = on[0...son.son] + virgul + on[son.son..] if son
          @k = "#{on}\n    #{Lua.anahtar(ad)} = #{yeni},\n#{@k[@kapanis..]}"
        end
        ayristir
        self
      end

      def sil(ad)
        while (g = @girdiler.reverse.find { |x| x.ad == ad })
          son = g.son
          son = $~.end(0) if @k.match(/\G\s*[,;]/, son)
          son = $~.end(0) if @k.match(/\G[ \t]*\n/, son)
          bas = g.bas
          bas -= 1 while bas.positive? && " \t".include?(@k[bas - 1])
          @k = @k[0...bas] + @k[son..]
          ayristir
        end
        self
      end

      def to_s = @k

      private

      def virgul_var?(g) = @k.match?(/\G(?:\s|--[^\n]*\n)*[,;]/, g.son)

      def hata = raise(AyarHatasi, "hypr-vars.lua düz bir tablo değil (içinde kod var); elle düzenlemeniz gerekiyor.")

      def ayristir
        i = atla(0)
        hata unless @k[i..].start_with?("return")
        i = atla(i + 6)
        hata unless @k[i] == "{"
        i += 1
        @girdiler = []
        loop do
          i = atla(i)
          break if @k[i] == "}"
          hata unless (e = @k.match(/\G(?:([A-Za-z_]\w*)|\["([^"\\]+)"\])/, i))

          j = atla(e.end(0))
          hata unless @k[j] == "=" && @k[j + 1] != "="
          d = atla(j + 1)
          son = deger_sonu(d)
          @girdiler << Girdi.new(e[1] || e[2], i, d, son)
          i = atla(son)
          i += 1 if ",;".include?(@k[i].to_s) && @k[i]
        end
        @kapanis = i
        hata unless atla(i + 1) >= @k.size
      end

      # Boşluk ve yorumları geçer.
      def atla(i)
        while (e = @k.match(/\G(?:\s+|--\[\[.*?\]\]|--[^\n]*)/m, i))
          i = e.end(0)
        end
        i
      end

      def deger_sonu(i)
        derinlik = 0
        son = i
        while i < @k.size
          if (e = @k.match(/\G(?:"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\[\[.*?\]\])/m, i))
            i = son = e.end(0)
            next
          end
          if @k[i, 2] == "--" || @k[i].match?(/\s/)
            i = atla(i)
            next
          end
          c = @k[i]
          return son if derinlik.zero? && ",;}".include?(c)

          derinlik += 1 if "{([".include?(c)
          derinlik -= 1 if "})]".include?(c)
          i += 1
          son = i
        end
        hata
      end
    end

    OKUYUCU = <<~'LUA'
      local hypr, dosya = arg[1], arg[2]
      package.path = hypr .. "/?.lua;" .. package.path
      local function j(v)
        local t = type(v)
        if t == "string" then
          return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
        elseif t == "number" or t == "boolean" then return tostring(v)
        elseif t == "table" then
          local r = {}
          if #v > 0 or next(v) == nil then
            for _, x in ipairs(v) do r[#r + 1] = j(x) end
            return "[" .. table.concat(r, ",") .. "]"
          end
          for k, x in pairs(v) do r[#r + 1] = j(tostring(k)) .. ":" .. j(x) end
          return "{" .. table.concat(r, ",") .. "}"
        end
        return "null"
      end
      local kullanici = {}
      local f = io.open(dosya)
      if f then f:close() kullanici = dofile(dosya) or {} end
      local k = j(kullanici)
      if k == "[]" then k = "{}" end
      print('{"varsayilan":' .. j(require("variables")) .. ',"kullanici":' .. k .. "}")
    LUA

    def degiskenleri_oku(hypr_klasoru, dosya)
      cikti, hata, durum = Open3.capture3("lua", "-e", "arg = { [1] = #{metin(hypr_klasoru)}, [2] = #{metin(dosya)} }\n#{OKUYUCU}")
      raise AyarHatasi, "Hyprland değişkenleri okunamadı: #{hata.lines.first&.strip}" unless durum.success?

      JSON.parse(cikti)
    rescue Errno::ENOENT
      raise AyarHatasi, "`lua` bulunamadı; kısayol ve uygulama ayarları için gerekli."
    end
  end
end
