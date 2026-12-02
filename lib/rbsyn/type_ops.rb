
module TypeOperations

  require_relative 'type_helper'

  def flatten_to_n(item, target)
    if item.class != Array 
      raise ArgumentError.new "Nestings not deep enough for item #{item}"

    elsif target == 0 
      item.flatten
    else
      item.map do |i|
        flatten_to_n(i, target -1)
      end
    end
  end

  def compute_targs(trec, tmeth, is_moi=false, peeknext: nil)
            #For dynamic types if we have been tracking, we could have multiple receiver types, multiple argument list types, and multiple return types. so each time compute targs returns it should return a list of form [[[]]] for each of the methods of trec we should match the receivers with the multiple associated signture lists (as we might have conflicting type signatures when searching for dynamic types. )

    # This is were you should allow it to use more than the first definition
    # TODO: we use only the first definition, ignoring overloaded method definitions
    #puts ("from type_ops.rb compute_targs: trec #{trec}\n\n")
    #type = tmeth[0]
    #binding.pry
    # if !is_moi
    #   targs = [tmeth[0].args]
    #   exp_tret = [tmeth[0].ret]
    #   param_matches = [index_of_var_in_ret(tmeth[0])]
    # else
    targs = tmeth.map {|t| t.args }
    exp_tret = tmeth.map {|t| t.ret}
    param_matches = tmeth.map {|t| index_of_var_in_ret(t)}
    # end
    # if targs.size > 1
    #   binding.pry
    # end
    if ENV.key? 'DISABLE_TYPES'
      x =  targs.map {|t| t.map { |targ| RDL::Type::DynamicType.new }} 
      return flatten_to_n(x, 2)
    end

    # handling multiple possible argument types for polymoprhism in the expected return. 

    accum = []
    targs.zip(exp_tret, param_matches).map {|argsig, retsig, parammatch|
      # t is the specific method signature we are on, among many
      # r is the expected return type
      accum << [[]]

      # add in a blank list for each enou method signature, (one list per method)
      argsig.zip(parammatch).map {|targ, param_index|
        
        # targ is the specific positional argument of the specific signature we are on
        case targ
          
        when RDL::Type::VarType
          # when the argument to be filled is a Type variable
          # we use the signatures return argument to find a match_aheading typevar in the return signature 
          # and use that position to look and see if the expected return has a filled type in that position
          match_ahead = nil
          match_behind = nil

          if !(trec.is_a?(RDL::Type::GenericType) && trec.base == retsig.base) || param_index.nil?
            # we don't perfom Union Operation if Return base is not the same as Receiver Base
            match_behind = nil
          else
            match_behind = trec.params[param_index]
          end
          if peeknext.nil? || param_index.nil?
            # don't bother lookahead if the varaible in the formal doesn't match anything in the expected return, or if there is no concrete expected to match
            match_ahead = nil
          else
            match_ahead = peeknext.params[param_index]
          end
        

          if match_ahead.is_a?(RDL::Type::VarType) || match_ahead.nil?
            # case where the expected return is not concrete yet
            # or the match_ahead spuriously has nothing to do with generic (not likely)
            # we enumerate all possibilities (this could be made more elegant for better constraints)
            all_types = ParentsHelper.getParents
            if !(ENV["ADD_DYN"] == "TRUE")
              all_types.delete("DynamicType")
            end
            temp_accum = []

            all_types.each do |conc|
              # for the k new concrete values which we can use to fill this formal_argument, clone the existing j arg lists k times and add each of the k args, gives j*k
              # new arg_lists
              conc = str_to_type(conc)
              accum[-1].each do |arglist|
                #binding.pry # THIS IS WHERE I AM TRYING TO CREATE THE UNION OPERATION

                if !match_behind.nil? && (conc <= match_behind)
                  conc = match_behind

                elsif !match_behind.nil? && !(match_behind <= conc)

                  conc = RDL::Type::UnionType.new(conc, match_behind)# this seems too simple there is probably a need for nesting consideration

                end

                dupe = arglist.clone << conc
                temp_accum << dupe
              end
            
            end
            accum[-1] = temp_accum

          else
            # case where there is a specific argument, so we can feel free to just add it to each possible copy of our current list need to add Unioning operation here too. 
            
            accum[-1].each do |i|
              # adding Union Operation
              if !match_behind.nil? && (match_ahead <= match_behind)
                i << match_behind
              elsif !match_behind.nil? && !(match_behind <= match_ahead)
                i << RDL::Type::UnionType.new([match_behind, match_ahead])
              else
                i << match_ahead
              end
            end
          end
        when RDL::Type::ComputedType
          if trec.is_a?(RDL::Type::DynamicType) && targ.code.to_s.include?("trec")

            i << RDL::Type::DynamicType.new()
          else
            bind = Class.new.class_eval { binding }
            bind.local_variable_set(:trec, trec)
            accum[-1].each do |i|
              begin
                i << targ.compute(bind)
              rescue Exception => e 
                raise e if e.is_a?(Timeout::Error) || (defined?(Timeout::ExitException) && e.is_a?(Timeout::ExitException)) # AI generated: let timeouts through (was swallowed here)
 
                targ.compute(bind) 
              end

            end 
          end

        else 
          accum[-1].each do |i|
            i << targ
          end
        end
      }
      
    }

    flatten_to_n(accum, 2)
  end

  def splitter(string)
    
    lst = []
    while string != ""
      flag = true
      index = -1
      while flag
        index = string.index(";", index + 1)
        if string[0 .. index].count("(") == string[0 .. index].count(")")
          lst << string[0 ... index]
          string = string[index + 1 ..]
          flag = false
        end
      end
    end
  end

  def type_to_string(tipe)
    if tipe.is_a?(String)
      return tipe
    end
    case tipe
    when RDL::Type::UnionType
      return "union(#{tipe.types.map {|i| type_to_string(i)}.join(";")})"
    when RDL::Type::NominalType
      return "#{tipe.name}"
    when RDL::Type::GenericType
      return "generic(#{type_to_string(tipe.base)};#{tipe.params.map {|i| type_to_string(i)}.join(";")})"
    when RDL::Type::VarType
      return "variable(#{tipe.name.to_s})"
    when RDL::Type::SingletonType
      raise StandardError "We shouldn't be converting singleton types to strings, that is not a reversible operation"
    else
      raise StandardError "No Type Found"
    end
  end

  def str_to_type(string)
    if !string.is_a?(String)
      return string
    end
    
    control = string[/\S+/]
    case control 
    when "union" 
      lst = splitter(string[5, -1])
      return RDL::Type::UnionType.new(lst.map {|i| str_to_type(i)})
    when "generic"
      lst = splitter(string[7, -1])
      RDL::Type::GenericType.new(str_to_type(lst[0]),*lst[1 ..].map {|i| str_to_type(i)})
    when "variable"
      lst = splitter(string[8, -1])
      RDL::Type::VarType.new(lst[0].to_sym)
    when "DynamicType"
      return RDL::Type::DynamicType.new()
    else
      return RDL::Type::NominalType.new(string.strip())
    end
  end

  def index_of_var_in_ret(method)
    #binding.pry
    args = method.args
    ret = method.ret
    if !ret.is_a?(RDL::Type::GenericType)
      return [nil]*args.size
    end 
    params = ret.params
    args.map {|i| params.index(i)}
    
  end

  # AI generated (2026-11-17): a signature accepts a call when the argument count fits (optional and rest arguments
  # allowed) and each argument is at or below the declared one; type variables, computed types and %dyn accept anything
  def sig_accepts?(t, targs)
    return true unless t.respond_to?(:args)
    formals = t.args
    rest = formals.find { |f| f.is_a?(RDL::Type::VarargType) }
    required = formals.count { |f| !f.is_a?(RDL::Type::OptionalType) && !f.is_a?(RDL::Type::VarargType) }
    return false if targs.size < required || (rest.nil? && targs.size > formals.size)
    targs.each_with_index.all? { |a, i|
      f = formals[i]
      f = rest if f.nil? || f.is_a?(RDL::Type::VarargType)
      f = f.type if f.is_a?(RDL::Type::OptionalType) || f.is_a?(RDL::Type::VarargType)
      next true if f.is_a?(RDL::Type::VarType) || f.is_a?(RDL::Type::ComputedType) || f.is_a?(RDL::Type::DynamicType)
      next true if !a.is_a?(RDL::Type::Type) || a.is_a?(RDL::Type::DynamicType)
      TypeOperations.leq_nc(a, f)
    }
  rescue StandardError
    false
  end

  def nil_ret?(t) # AI generated
    (t.is_a?(RDL::Type::SingletonType) && t.val.nil?) || (t.is_a?(RDL::Type::NominalType) && t.name == "NilClass")
  end

  def compute_tout(trec, tmethod, targs)

    # TODO: we use only the first definition, ignoring overloaded method definitions
    # BR: Note: this might be where our problem of duplicates is happening. 
    # BR: Updated to include overloaded method definitions.  
    
    # tmethod.each do |t| # AI altered (2026-11-17): the first signature that accepts the arguments, nil results last
    fits = tmethod.select { |t| sig_accepts?(t, targs) } # AI generated
    ordered = (fits.empty? ? tmethod : fits).each_with_index.sort_by { |t, i| [nil_ret?(t.ret) ? 1 : 0, i] }.map(&:first) # AI generated: none fits: as before
    ordered.each do |t| # AI generated

      # begin
      #   #BR: TODO force this next statement to respect variance. 
      #   #BR: This is making sure that if the actual argument provided is NOT a subtype of the prescribed type as defined in the signature, and the prescribed type is not a Variable Type, that the system will ignore. But this may be redundant. 
      #   if targs.zip(t.args).any? {|actual, prescribed| !(str_to_type(actual) <= prescribed) && !(prescribed.is_a?(RDL::Type::VarType) || prescribed.is_a?(RDL::Type::ComputedType)) }
      #     next
      #   end
      # rescue Exception => e
      #   binding.pry
      # end 

      #type = tmeth[0]
      return RDL::Type::DynamicType.new if ENV.key? 'DISABLE_TYPES'

      tret = t.ret
      
      case tret
      when RDL::Type::ComputedType
        if trec.is_a?(RDL::Type::DynamicType) && tret.code.to_s.include?("trec")
          # binding.pry
          return RDL::Type::DynamicType.new()
        end
        bind = Class.new.class_eval { binding }
        bind.local_variable_set(:trec, trec)
        bind.local_variable_set(:targs, targs)
        return tret.compute(bind)
      
      when RDL::Type::DynamicType
        # BR TODO: THIS IS WHERE THE DYNAMIC TYPES SHOULD BE REASSIGNED IF THE TYPE IS KNOWN TO EXIST, THIS MIGHT BE A BETTER WAY TO OPTIMIZE
        return RDL::Type::DynamicType.new()

      when RDL::Type::VarType
        if tret.name == :self
          return trec
        else

          params = RDL::Wrap.get_type_params(trec.base.to_s)[0]
          idx = params.index(tret.name)
          raise RbSynError, "unexpected" if idx.nil?
          return trec.params[idx]
        end
      # when RDL::Type::GenericType
      #   # THIS IS ADDED TO LINK THE PARAMETERIZED ARGUMENTS IN THE GENERIC RETURN TO THE PARAMETERS IN THE FORMAL ARGUMENTS 
      #   
      #   #
      #   #binding.pry
      #   # fill in to get generics fully up and running. 
      #   if t.is_a(RDL::Type.GenericType)
      #   indices = index_of_var_in_ret(t)
      #   binding.pry
      #   merged_params = []
      #   indices.zip(targs).each do |ind, tipe|
      #     if ind.nil?
      #       next
      #     else
      #       merged_params[ind] = tipe
      #     end
      #   end

      #   if trec.is_a?(RDL::Type::GenericType) && trec.base == tret.base
      #     merged_params = merged_params.zip(trec.params).map do |pre, post|
      #       if post <= pre
      #         pre
            
      #       elsif !(pre <= post)
      #         RDL::Type::UnionType.new(pre, post)
      #       end
      #     end
      #   end

      #   return RDL::Type::GenericType.new(tret.base, *merged_params)
      else
        return tret
      end
    end
  end

  def parents_of(trecv)
    #binding.pry

    case trecv
    when RDL::Type::SingletonType
      cls = trecv.val
      if cls.is_a? Class
        cls.ancestors.map { |klass| RDL::Util.add_singleton_marker(klass.to_s) }
      else
        if  !( (cls == true || cls == false || cls.nil? || cls.is_a?(Symbol) || cls.is_a?(Class)) || cls.is_a?(Regexp))
          binding.pry
          raise RbSynError, "unexpected singleton type #{cls}"
        end
        cls.class.ancestors.map { |klass| klass.to_s }
      end
    when RDL::Type::PreciseStringType
      String.ancestors.map { |klass| klass.to_s }
    when RDL::Type::UnionType
      trecv.types.map { |type| parents_of type }.flatten
    when RDL::Type::GenericType
      if trecv.base.name == 'ActiveRecord_Relation'
        # puts trecv
        # binding.pry
        parents_of(trecv.base) + parents_of(trecv.params[0])
      else
        parents_of trecv.base
      end
    when RDL::Type::OptionalType
      parents_of trecv.type
    when RDL::Type::NominalType
      
      RDL::Util.to_class(trecv.name).ancestors.map { |klass| klass.to_s }
    when RDL::Type::FiniteHashType
      Hash.ancestors.map { |klass| klass.to_s }
    when RDL::Type::BotType
      []
    when RDL::Type::DynamicType 

      ParentsHelper.getParents()
    else
      binding.pry
      raise RbSynError, "unhandled type #{trecv.inspect}"

    end
  end

  def constructable?(targs, tenv, strict=false)
    bool = Proc.new { |targ| targ <= RDL::Globals.types[:bool] }
    targs.all? { |targ|
      case targ
      when RDL::Type::BotType, RDL::Type::TopType
        false
      when RDL::Type::FiniteHashType
        if strict
          targ.elts.values.all? { |v| constructable? [v], tenv, strict }
        else
          targ.elts.values.any? { |v| constructable? [v], tenv, strict }
        end
      when RDL::Type::OptionalType
        constructable? [targ.type], tenv, strict
      when RDL::Type::NominalType
        tenv.any? { |t| t <= targ }
      when RDL::Type::UnionType
        targ.types.any? { |t| constructable? [t], tenv, strict }
      when RDL::Type::SingletonType
        if [Symbol, TrueClass, FalseClass].include? targ.val.class
          true
        else
          raise RbSynError, "unhandled type #{targ.inspect}"
        end
      when bool
        true
      else
        raise RbSynError, "unhandled type #{targ.inspect}"
      end
    
  
    }
  end

  def types_from_tenv(tenv)
    tenv.values.to_set
  end


  def merge_methods(left, right)

    # merged = Marshal.load(Marshal.dump(left))  # AI altered: full deep copy per merge; only the lists appended to below need copying
    merged = copy_method_entry(left) # AI generated
    right[:type].zip(right[:effect]).map {|type, effect| 
      if !(merged[:type].any? {|t| t.args == type.args})
        merged[:type].append(type)
        merged[:effect].append(effect)
      end
    }
    merged
  end

  # AI generated: cheaper replacement for Marshal deep copies of RDL method tables in methods_of/merge_methods.
  # The copies exist so merge_methods' appends never reach RDL's own lists. Copy each method entry's hash and
  # its :type/:effect/:read/:write lists, but share the signature objects, which callers only read. Exception:
  # a signature whose return type is generic is still deep-copied, because Reachability#chains_with_type
  # assigns into chain.last.params, and compute_tout returns the signature's own return type object.
  def copy_class_methods(class_methods) # AI generated
    return nil if class_methods.nil?
    class_methods.each_with_object({}) { |(meth, entry), out| out[meth] = copy_method_entry(entry) }
  end

  def copy_method_entry(entry) # AI generated
    copy = entry.dup
    copy[:type] = entry[:type].map { |sig| signature_needs_deep_copy?(sig) ? Marshal.load(Marshal.dump(sig)) : sig } if entry[:type].is_a?(Array)
    [:effect, :read, :write].each { |kind| copy[kind] = entry[kind].dup if entry[kind].is_a?(Array) }
    copy
  end

  def signature_needs_deep_copy?(sig) # AI generated
    sig.is_a?(RDL::Type::MethodType) && sig.ret.is_a?(RDL::Type::GenericType)
  end

  def methods_of(trecv)
    # >>> INSTRUMENTATION M (AI generated, remove) >>>
    if ENV["DBG_DYN"]
      __m0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      __r = methods_of_uninstrumented(trecv)
      $__mo_calls = ($__mo_calls || 0) + 1
      $__mo_secs = ($__mo_secs || 0.0) + (Process.clock_gettime(Process::CLOCK_MONOTONIC) - __m0)
      return __r
    end
    methods_of_uninstrumented(trecv)
  end

  # def methods_of_uninstrumented(trecv) # AI altered (2026-10-19): now cached, see methods_of_cached below
  def methods_of_uninstrumented(trecv) # AI generated
    # return methods_of_build(trecv) if ENV.key?("NO_METHODS_CACHE") # AI generated: NO_METHODS_CACHE=1 disables the cache # AI altered: DYN_ONLY_MOI
    return methods_of_dyn_only_moi(trecv, methods_of_build(trecv)) if ENV.key?("NO_METHODS_CACHE") # AI generated: NO_METHODS_CACHE=1 disables the cache
    methods_of_cached(trecv) # AI generated
  end

  # AI generated (2026-10-19): methods_of rebuilt the merged method table from every parent class on every call (14% of
  # a profiled discussion_build run). The merged table is cached per (receiver type, ADD_DYN, DYN_RECV_ALL) and the whole
  # cache is dropped when TypeOperations.methods_gen changes, which is bumped on every change to RDL's method tables
  # (RDL::Info add/set/set!/remove, ParentsHelper window changes, with_condition_terms restore). Callers modify the
  # result (Reachability deletes :__getobj__, generic return types are overwritten), so each call gets a copy.
  @@methods_gen = 0 # AI generated
  def self.bump_methods_gen # AI generated
    @@methods_gen += 1
  end

  def self.methods_gen # AI generated
    @@methods_gen
  end

  # AI generated (2026-10-20): subtype check that does not record bounds. RDL's `a <= b` appends to ubounds/lbounds of
  # finite hash and tuple types on every success (bookkeeping for RDL's promote!, which rbsyn never uses). Our error
  # checks compared the same argument hash type ~540k times, its bound lists grew without limit, and fn_call's
  # Marshal deep copy then serialized 0.3-1.1 GB per call (overview_example). Identical objects are always subtypes.
  # Note RDL does not pass no_constraint to its recursive calls, so hash types nested in unions can still record.
  def self.leq_nc(left, right) # AI generated
    left.equal?(right) || RDL::Type::Type.leq(left, right, no_constraint: true)
  end

  def methods_of_cached(trecv) # AI generated
    $__methods_cache = {} if $__methods_cache.nil? || $__methods_cache_gen != @@methods_gen
    $__methods_cache_gen = @@methods_gen
    # key = [trecv.class.name, trecv.to_s, ENV["ADD_DYN"], ENV.key?("DYN_RECV_ALL")] # AI altered: key also holds DYN_ONLY_MOI
    key = [trecv.class.name, trecv.to_s, ENV["ADD_DYN"], ENV.key?("DYN_RECV_ALL"), ENV.key?("DYN_ONLY_MOI")] # AI generated
    # table = ($__methods_cache[key] ||= methods_of_build(trecv)) # AI altered: see methods_of_dyn_only_moi
    table = ($__methods_cache[key] ||= methods_of_dyn_only_moi(trecv, methods_of_build(trecv))) # AI generated
    copy_class_methods(table)
  end

  # AI generated (2026-11-08, experiment): with DYN_ONLY_MOI=1, during inference a receiver of KNOWN type is offered only
  # the %dyn placeholder for every method that has one, not the learned signatures as well. The placeholder already
  # produces every program text the learned signature does (any argument, %dyn result), so the typed copies duplicate
  # expansion work until their holes are filled (dedupe_key keeps hole types). Cost: hole fills are no longer guided
  # by learned argument types. Off by default; the typed search (ADD_DYN != TRUE) is never affected.
  def methods_of_dyn_only_moi(trecv, table) # AI generated
    return table unless ENV.key?("DYN_ONLY_MOI") && ENV["ADD_DYN"] == "TRUE"
    return table if trecv.is_a?(RDL::Type::DynamicType)
    placeholders = parents_for_placeholders(trecv).reduce({}) { |acc, klass|
      methods = copy_class_methods(RDL::Globals.info.info[klass])
      next acc if methods.nil?
      methods.each { |m, val| acc[m] = acc.key?(m) ? merge_methods(acc[m], val) : val }
      acc
    }
    if ENV["DBG_DYN"] # INSTRUMENTATION DO (AI generated, remove)
      replaced = (table.keys & placeholders.keys).select { |m| table[m][:type].map(&:to_s) != placeholders[m][:type].map(&:to_s) }
      warn "[DO] #{trecv}: placeholder-only for #{replaced.map { |m| "#{m} (#{table[m][:type].map(&:to_s).join(' | ')})" }.join('; ')[0, 300]}" unless replaced.empty?
    end # INSTRUMENTATION DO
    table.merge(placeholders)
  end

  def parents_for_placeholders(trecv) # AI generated: the placeholder classes methods_of_build adds for this receiver
    parents = ["DynamicType"]
    parents << "[s]DynamicType" if trecv.is_a?(RDL::Type::SingletonType) && trecv.val.is_a?(Class)
    parents
  end

  def methods_of_build(trecv) # AI generated: the previous body of methods_of_uninstrumented, unchanged
    # <<< INSTRUMENTATION M <<<

    # parents = parents_of(trecv) # AI altered (2026-10-19): see ROLLBACK note below
    # !!! ROLLBACK POINT (AI generated, 2026-10-19). To restore the old behaviour run with DYN_RECV_ALL=1, or delete  !!!
    # !!! this block and uncomment the line above.                                                                     !!!
    # During inference, a receiver of UNKNOWN type (%dyn) is offered only the DynamicType placeholder methods. Before,
    # parents_of(%dyn) returned every declared class, so every signature learned for a method on ANY class was offered
    # as a separate option. Those options all produce the same program text as the placeholder (which already accepts
    # any argument and returns %dyn), so they only duplicated candidates: 19 options per step instead of 10 in
    # discussion_build, ~34k alternatives for a depth-3 hole, SystemStackError. Learned signatures still apply wherever
    # the receiver's class is known. The user thinks the type information may be worth keeping here; revisit later.
    if ENV["ADD_DYN"] == "TRUE" && trecv.is_a?(RDL::Type::DynamicType) && !ENV.key?("DYN_RECV_ALL") # AI generated
      # parents = ["DynamicType"] # AI altered (2026-10-19): class-method placeholders live under [s]DynamicType; without
      #                            # them the effect search built e.g. EmailToken.confirm on a %dyn receiver that
      #                            # methods_of did not offer (activate, check_site_contact_username)
      parents = ["DynamicType", "[s]DynamicType"] # AI generated: a value of unknown type may also be a class
    else # AI generated
      parents = parents_of(trecv) # AI generated
    end # AI generated

      if ENV["ADD_DYN"] == "TRUE"
        parents.append("DynamicType") unless parents.include?("DynamicType")
        # AI generated: a class receiver (the class object itself) can also take class methods, and class-method
        # placeholders declared as 'self.m' on DynamicType are stored under "[s]DynamicType", which was never searched
        # (so e.g. DiasporaUser.exists? was never offered). Instance receivers keep only "DynamicType".
        if trecv.is_a?(RDL::Type::SingletonType) && trecv.val.is_a?(Class) # AI generated
          parents.append("[s]DynamicType") unless parents.include?("[s]DynamicType") # AI generated
        end # AI generated
      end
    # x = Hash[*parents.map { |klass|
        
    #     RDL::Globals.info.info[klass]
    #   }.reject(&:nil?).collect { |h| h.to_a }.flatten]
    #   
    
  
    parents.reduce({}) {|acc, klass| 
      # get rid of duplicates since dynamic types might introduce such duplicates. 
      # methods = Marshal.load(Marshal.dump(RDL::Globals.info.info[klass]))  # AI altered: deep-copied every method of every
      #                                                                     # ancestor on each call; see copy_class_methods
      methods = copy_class_methods(RDL::Globals.info.info[klass]) # AI generated
      if methods == nil
        acc
      else
        j = methods.reduce(acc) {|ac, (key, val)|
          if ac.has_key?(key)
            merged = merge_methods(ac[key], val)
            ac[key] =  merged
          else
            ac[key] = val
          end
          ac
        }
        acc = j
        acc
        
      end
    }
    

    
  end
end
# AI generated (2026-10-19): every change to RDL's method tables invalidates the methods_of cache (see methods_of_cached)
module RDLInfoMethodsGen # AI generated
  [:add, :set, :set!, :remove].each do |m|
    define_method(m) do |*args, **kw, &blk|
      TypeOperations.bump_methods_gen
      super(*args, **kw, &blk)
    end
  end
end
RDL::Info.prepend(RDLInfoMethodsGen) # AI generated
