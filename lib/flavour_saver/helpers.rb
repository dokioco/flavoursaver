require 'delegate'
require 'ostruct'

module FlavourSaver
  module Helpers
    class Defaults
      def with(args)
        yield.contents args
      end

      def each(collection)
        return unless collection.respond_to?(:each)

        Dispatch.check_iterable!(collection)
        r = []
        count = 0
        collection.each do |element|
          r << yield.contents(element, 'index' => count)
          count += 1
        end
        yield.rendered!
        r.join ''
      end

      def if(truthy)
        truthy = false if truthy.respond_to?(:size) && (truthy.size == 0)
        if truthy
          yield.contents
        else
          yield.inverse
        end
      end

      def unless(falsy,&b)
        falsy = false if falsy.respond_to?(:size) && (falsy.size == 0)
        self.if(!falsy,&b)
      end

      def this
        @source || self
      end

      def log(message)
        FlavourSaver.logger.debug("FlavourSaver: #{message}")
        ''
      end
    end

    class Decorator < Defaults

      def initialize(locals, source)
        @source = source
        mixin = Module.new do
          locals.each do |name,impl|
            define_method name, &impl
          end
        end
        extend(mixin)
      end

      # The wrapped object. Not an instance method, which a helper or local of
      # the same name could replace.
      def self.source_of(decorator)
        decorator.instance_variable_get(:@source)
      end

      def array?
        !!@source.is_a?(Array)
      end

      def [](accessor)
        if array?
          if accessor.match /[0-9]+/
            return @source.at(accessor.to_i)
          end
        end
        @source[accessor]
      end

      def respond_to?(name)
        super || @source.respond_to?(name)
      end

      def method_missing(name,*args,&b)
        # I would rather have it raise a NameError, but Moustache
        # compatibility requires that missing helpers return
        # nothing. A good place for bugs to hide.
        #
        # SECURITY: public_send here is load-bearing, not stylistic. Do not
        # change it to send: private Kernel methods (system, eval, exec...)
        # are only unreachable from templates because this skips them, even
        # on a context that overreports respond_to?.
        #
        # public_send alone isn't enough, since a template can choose which
        # object it calls (system is public on Kernel itself), so
        # Runtime#evaluate_call also runs Dispatch.check! before a template's
        # call gets here. The check isn't in this method because helpers also
        # come through here, and they are trusted.
        @source.public_send(name, *args, &b) if @source.respond_to? name
      end
    end

    module_function

    def registered_helpers
      @registered_helpers ||= {}
    end

    def register_helper(method,&b)
      if !method.is_a?(Symbol) && method.respond_to?(:name)
        registered_helpers[method.name.to_sym] = method
      elsif b
        registered_helpers[method.to_sym] = b
      end
    end

    def deregister_helper(*names)
      names.each do |name|
        registered_helpers.delete(name.to_sym)
      end
    end

    def reset_helpers
      @registered_helpers = {}
    end

    def decorate_with(context, helper_names=[], locals={})
      helpers = if helper_names.any?
                  helper_names = helper_names.map(&:to_sym)
                  registered_helpers.select { |k,v| helper_names.member? k }.merge(locals)
                else
                  helpers = registered_helpers
                end
      helpers = helpers.merge(locals)

      # Tilt wants OpenStructs, but we commonly use hashes
      # This will ensure that all hashes are converted at the time of use,
      # so that even nested hashes behave as they did with handlebars.rb
      if context.is_a? Hash
        context = OpenStruct.new context
      end

      Decorator.new(helpers, context)
    end

  end
end
