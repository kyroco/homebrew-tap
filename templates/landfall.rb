# Written from templates/landfall.rb by .github/workflows/update.yml; change it there.
class Landfall < Formula
  desc "Lets many AI coding agents land their work on one git branch at once"
  homepage "https://kyroco.github.io/landfall/"
  version "@VERSION@"
  license "Apache-2.0"

  on_macos do
    depends_on arch: :arm64

    url "https://github.com/kyroco/landfall/releases/download/v@VERSION@/landfall-server-mac-arm64"
    sha256 "@landfall-server-mac-arm64@"

    resource "agent" do
      url "https://github.com/kyroco/landfall/releases/download/v@VERSION@/landfall-mac-arm64"
      sha256 "@landfall-mac-arm64@"
    end
  end

  on_linux do
    depends_on arch: :x86_64

    url "https://github.com/kyroco/landfall/releases/download/v@VERSION@/landfall-server-linux-x86_64"
    sha256 "@landfall-server-linux-x86_64@"

    resource "agent" do
      url "https://github.com/kyroco/landfall/releases/download/v@VERSION@/landfall-linux-x86_64"
      sha256 "@landfall-linux-x86_64@"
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
    others = ORIGINAL_PATHS.uniq.reject { |folder| folder == HOMEBREW_PREFIX/"bin" }
                           .product(["landfall", "landfall-server"])
                           .map { |folder, program| folder/program }
                           .select(&:file?)
    return said if others.empty?

    said + <<~EOS

      An older Landfall is still on your PATH. Remove it with this line, then open a new terminal:
        rm #{others.map { |other| "'#{other}'" }.join(" ")}
      A server you had started from it needs one last restart. In its clone, run
      landfall-server stop, then landfall-server start --stay-up with the flags you use.
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/landfall-server --version")
    assert_match version.to_s, shell_output("#{bin}/landfall --version")
  end
end
