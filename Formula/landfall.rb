# Written from templates/landfall.rb by .github/workflows/update.yml; change it there.
class Landfall < Formula
  desc "Lets many AI coding agents land their work on one git branch at once"
  homepage "https://kyroco.github.io/landfall/"
  version "1.2.1"
  license "Apache-2.0"

  on_macos do
    depends_on arch: :arm64

    url "https://github.com/kyroco/landfall/releases/download/v1.2.1/landfall-server-mac-arm64"
    sha256 "1ee7f8678b8c649f1665eb1be5be2676d728274989ff7c1139344ed3f85f0fc7"

    resource "agent" do
      url "https://github.com/kyroco/landfall/releases/download/v1.2.1/landfall-mac-arm64"
      sha256 "5226150e0578430fdaf31c0d9b799811013fa0b496f81051d80e42dde7002c65"
    end
  end

  on_linux do
    depends_on arch: :x86_64

    url "https://github.com/kyroco/landfall/releases/download/v1.2.1/landfall-server-linux-x86_64"
    sha256 "0448a80ce1d0e9ee0ee79ada41bf506512ab08e3b2c13ec6ad367462c0365b72"

    resource "agent" do
      url "https://github.com/kyroco/landfall/releases/download/v1.2.1/landfall-linux-x86_64"
      sha256 "5bad5897c115f8f68f36779466bcd298adbc8cfdf3a0c0952208ba4d039933b9"
    end
  end

  # The copies the curl install line put in Homebrew's folder make way.
  link_overwrite "bin/landfall", "bin/landfall-server"

  def install
    bin.install Dir["landfall-server-*"].first => "landfall-server"
    resource("agent").stage { bin.install Dir["landfall-*"].first => "landfall" }
  end

  def caveats
    said = <<~EOS
      Start a server, in a clone of your repository:
        landfall-server start --stay-up
      After brew upgrade, a running server goes on as the new version by itself.
    EOS
    # Copies the curl install line put in another folder, which Homebrew may not touch.
    # Only a program that says it is Landfall is named.
    others = ORIGINAL_PATHS.uniq.product(["landfall", "landfall-server"]).filter_map do |folder, program|
      other = folder/program
      next if !other.file? || !other.executable? || other.realpath.to_s.start_with?("#{HOMEBREW_CELLAR}/")

      other if Utils.popen_read(other, "--version", err: :close).start_with?("#{program} ")
    end
    return said if others.empty?

    said + <<~EOS

      An older Landfall is still on your PATH. Remove it with this line, then open a new terminal:
        rm #{others.map { |other| Shellwords.escape(other.to_s) }.join(" ")}
      A server you had started from it needs one last restart. In its clone, run
      landfall-server stop, then landfall-server start --stay-up with the flags you use.
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/landfall-server --version")
    assert_match version.to_s, shell_output("#{bin}/landfall --version")
  end
end
