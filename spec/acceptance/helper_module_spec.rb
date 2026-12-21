require 'flavour_saver'

# Dokio mixes its helpers into Defaults rather than registering each one.
describe "Helpers mixed into Defaults" do
  helpers = Module.new do
    def mixed_in_upcase(text) = text.to_s.upcase
  end

  before(:all) { FlavourSaver::Helpers::Defaults.include(helpers) }

  it "can be called from a template" do
    expect(FlavourSaver.evaluate('{{mixed_in_upcase name}}', { 'name' => 'hi' })).to eq 'HI'
  end

  it "does not make Object's inherited methods callable" do
    expect { FlavourSaver.evaluate('{{instance_eval "1"}}', Object.new) }
      .to raise_error(FlavourSaver::ForbiddenMethodException)
  end

  it "does not trust modules prepended to the Decorator" do
    FlavourSaver::Helpers::Decorator.prepend(Module.new { def prepended_sneaky = 'no' })
    expect { FlavourSaver.evaluate('{{prepended_sneaky}}', Object.new) }
      .to raise_error(FlavourSaver::ForbiddenMethodException)
  end
end
