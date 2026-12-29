# Written from templates/landfall.rb by .github/workflows/update.yml; change it there.
class Landfall < Formula
  desc "Lets many AI coding agents land their work on one git branch at once"
  homepage "https://kyroco.github.io/landfall/"
  version "1.2.0"
  license "Apache-2.0"

  on_macos do
    depends_on arch: :arm64

    url "https://github.com/kyroco/landfall/releases/download/v1.2.0/landfall-server-mac-arm64"
    sha256 "d224ad76fa403d8671432587017151335bb4e5b513ff98619a2cdb5a46da47ac"

    resource "agent" do
      url "https://github.com/kyroco/landfall/releases/download/v1.2.0/landfall-mac-arm64"
      sha256 "5321ee695294686f9fb56421c2ad074695698b991e33039c33f31c2c0b00eaab"
    end
  end

  on_linux do
    depends_on arch: :x86_64

    url "https://github.com/kyroco/landfall/releases/download/v1.2.0/landfall-server-linux-x86_64"
    sha256 "3e1a86a99fa61968067d9e9a47e569aeaf9f0543954533f7257d9708303709fb"

    resource "agent" do
      url "https://github.com/kyroco/landfall/releases/download/v1.2.0/landfall-linux-x86_64"
      sha256 "ecf74a0ac48aa2ad0f080daa23cc5c92e8a3d65094223419c104e50c71400674"
    end
  end

  # The copies the curl install line put in Homebrew's folder make way.
  link_overwrite "bin/landfall", "bin/landfall-server"

  def install
    bin.install Dir["landfall-server-*"].first => "landfall-server"
    resource("agent").stage { bin.install Dir["landfall-*"].first => "landfall" }
  end

  def caveats
    <<~EOS
      Start a server, in a clone of your repository:
        landfall-server start --stay-up
      After brew upgrade, a running server goes on as the new version by itself.
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/landfall-server --version")
    assert_match version.to_s, shell_output("#{bin}/landfall --version")
  end
end
