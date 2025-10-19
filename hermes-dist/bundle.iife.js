(function() {
  "use strict";
  const DEV = false;
  var is_array = Array.isArray;
  var index_of = Array.prototype.indexOf;
  var get_descriptor = Object.getOwnPropertyDescriptor;
  var object_prototype = Object.prototype;
  var array_prototype = Array.prototype;
  var get_prototype_of = Object.getPrototypeOf;
  const DERIVED = 1 << 1;
  const EFFECT = 1 << 2;
  const RENDER_EFFECT = 1 << 3;
  const BLOCK_EFFECT = 1 << 4;
  const BRANCH_EFFECT = 1 << 5;
  const ROOT_EFFECT = 1 << 6;
  const BOUNDARY_EFFECT = 1 << 7;
  const UNOWNED = 1 << 8;
  const DISCONNECTED = 1 << 9;
  const CLEAN = 1 << 10;
  const DIRTY = 1 << 11;
  const MAYBE_DIRTY = 1 << 12;
  const INERT = 1 << 13;
  const DESTROYED = 1 << 14;
  const EFFECT_RAN = 1 << 15;
  const EFFECT_TRANSPARENT = 1 << 16;
  const HEAD_EFFECT = 1 << 19;
  const EFFECT_HAS_DERIVED = 1 << 20;
  const EFFECT_IS_UPDATING = 1 << 21;
  const STATE_SYMBOL = Symbol("$state");
  function equals(value) {
    return value === this.v;
  }
  function not_equal(a, b) {
    return a !== b;
  }
  function effect_update_depth_exceeded() {
    {
      throw new Error(`https://svelte.dev/e/effect_update_depth_exceeded`);
    }
  }
  function state_descriptors_fixed() {
    {
      throw new Error(`https://svelte.dev/e/state_descriptors_fixed`);
    }
  }
  function state_prototype_fixed() {
    {
      throw new Error(`https://svelte.dev/e/state_prototype_fixed`);
    }
  }
  function state_unsafe_mutation() {
    {
      throw new Error(`https://svelte.dev/e/state_unsafe_mutation`);
    }
  }
  let tracing_mode_flag = false;
  const UNINITIALIZED = Symbol();
  const NAMESPACE_SVG = "http://www.w3.org/2000/svg";
  const NAMESPACE_MATHML = "http://www.w3.org/1998/Math/MathML";
  let component_context = null;
  function set_component_context(context) {
    component_context = context;
  }
  function is_runes() {
    return true;
  }
  function proxy(value) {
    if (typeof value !== "object" || value === null || STATE_SYMBOL in value) {
      return value;
    }
    const prototype = get_prototype_of(value);
    if (prototype !== object_prototype && prototype !== array_prototype) {
      return value;
    }
    var sources = /* @__PURE__ */ new Map();
    var is_proxied_array = is_array(value);
    var version = /* @__PURE__ */ state(0);
    var reaction = active_reaction;
    var with_parent = (fn) => {
      var previous_reaction = active_reaction;
      set_active_reaction(reaction);
      var result = fn();
      set_active_reaction(previous_reaction);
      return result;
    };
    if (is_proxied_array) {
      sources.set("length", /* @__PURE__ */ state(
        /** @type {any[]} */
        value.length
      ));
    }
    return new Proxy(
      /** @type {any} */
      value,
      {
        defineProperty(_, prop, descriptor) {
          if (!("value" in descriptor) || descriptor.configurable === false || descriptor.enumerable === false || descriptor.writable === false) {
            state_descriptors_fixed();
          }
          var s = sources.get(prop);
          if (s === void 0) {
            s = with_parent(() => /* @__PURE__ */ state(descriptor.value));
            sources.set(prop, s);
          } else {
            set(
              s,
              with_parent(() => proxy(descriptor.value))
            );
          }
          return true;
        },
        deleteProperty(target, prop) {
          var s = sources.get(prop);
          if (s === void 0) {
            if (prop in target) {
              sources.set(
                prop,
                with_parent(() => /* @__PURE__ */ state(UNINITIALIZED))
              );
              update_version(version);
            }
          } else {
            if (is_proxied_array && typeof prop === "string") {
              var ls = (
                /** @type {Source<number>} */
                sources.get("length")
              );
              var n = Number(prop);
              if (Number.isInteger(n) && n < ls.v) {
                set(ls, n);
              }
            }
            set(s, UNINITIALIZED);
            update_version(version);
          }
          return true;
        },
        get(target, prop, receiver) {
          if (prop === STATE_SYMBOL) {
            return value;
          }
          var s = sources.get(prop);
          var exists = prop in target;
          if (s === void 0 && (!exists || get_descriptor(target, prop)?.writable)) {
            s = with_parent(() => /* @__PURE__ */ state(proxy(exists ? target[prop] : UNINITIALIZED)));
            sources.set(prop, s);
          }
          if (s !== void 0) {
            var v = get(s);
            return v === UNINITIALIZED ? void 0 : v;
          }
          return Reflect.get(target, prop, receiver);
        },
        getOwnPropertyDescriptor(target, prop) {
          var descriptor = Reflect.getOwnPropertyDescriptor(target, prop);
          if (descriptor && "value" in descriptor) {
            var s = sources.get(prop);
            if (s) descriptor.value = get(s);
          } else if (descriptor === void 0) {
            var source2 = sources.get(prop);
            var value2 = source2?.v;
            if (source2 !== void 0 && value2 !== UNINITIALIZED) {
              return {
                enumerable: true,
                configurable: true,
                value: value2,
                writable: true
              };
            }
          }
          return descriptor;
        },
        has(target, prop) {
          if (prop === STATE_SYMBOL) {
            return true;
          }
          var s = sources.get(prop);
          var has = s !== void 0 && s.v !== UNINITIALIZED || Reflect.has(target, prop);
          if (s !== void 0 || active_effect !== null && (!has || get_descriptor(target, prop)?.writable)) {
            if (s === void 0) {
              s = with_parent(() => /* @__PURE__ */ state(has ? proxy(target[prop]) : UNINITIALIZED));
              sources.set(prop, s);
            }
            var value2 = get(s);
            if (value2 === UNINITIALIZED) {
              return false;
            }
          }
          return has;
        },
        set(target, prop, value2, receiver) {
          var s = sources.get(prop);
          var has = prop in target;
          if (is_proxied_array && prop === "length") {
            for (var i = value2; i < /** @type {Source<number>} */
            s.v; i += 1) {
              var other_s = sources.get(i + "");
              if (other_s !== void 0) {
                set(other_s, UNINITIALIZED);
              } else if (i in target) {
                other_s = with_parent(() => /* @__PURE__ */ state(UNINITIALIZED));
                sources.set(i + "", other_s);
              }
            }
          }
          if (s === void 0) {
            if (!has || get_descriptor(target, prop)?.writable) {
              s = with_parent(() => /* @__PURE__ */ state(void 0));
              set(
                s,
                with_parent(() => proxy(value2))
              );
              sources.set(prop, s);
            }
          } else {
            has = s.v !== UNINITIALIZED;
            set(
              s,
              with_parent(() => proxy(value2))
            );
          }
          var descriptor = Reflect.getOwnPropertyDescriptor(target, prop);
          if (descriptor?.set) {
            descriptor.set.call(receiver, value2);
          }
          if (!has) {
            if (is_proxied_array && typeof prop === "string") {
              var ls = (
                /** @type {Source<number>} */
                sources.get("length")
              );
              var n = Number(prop);
              if (Number.isInteger(n) && n >= ls.v) {
                set(ls, n + 1);
              }
            }
            update_version(version);
          }
          return true;
        },
        ownKeys(target) {
          get(version);
          var own_keys = Reflect.ownKeys(target).filter((key2) => {
            var source3 = sources.get(key2);
            return source3 === void 0 || source3.v !== UNINITIALIZED;
          });
          for (var [key, source2] of sources) {
            if (source2.v !== UNINITIALIZED && !(key in target)) {
              own_keys.push(key);
            }
          }
          return own_keys;
        },
        setPrototypeOf() {
          state_prototype_fixed();
        }
      }
    );
  }
  function update_version(signal, d = 1) {
    set(signal, signal.v + d);
  }
  function destroy_derived_effects(derived) {
    var effects = derived.effects;
    if (effects !== null) {
      derived.effects = null;
      for (var i = 0; i < effects.length; i += 1) {
        destroy_effect(
          /** @type {Effect} */
          effects[i]
        );
      }
    }
  }
  function get_derived_parent_effect(derived) {
    var parent = derived.parent;
    while (parent !== null) {
      if ((parent.f & DERIVED) === 0) {
        return (
          /** @type {Effect} */
          parent
        );
      }
      parent = parent.parent;
    }
    return null;
  }
  function execute_derived(derived) {
    var value;
    var prev_active_effect = active_effect;
    set_active_effect(get_derived_parent_effect(derived));
    {
      try {
        destroy_derived_effects(derived);
        value = update_reaction(derived);
      } finally {
        set_active_effect(prev_active_effect);
      }
    }
    return value;
  }
  function update_derived(derived) {
    var value = execute_derived(derived);
    var status = (skip_reaction || (derived.f & UNOWNED) !== 0) && derived.deps !== null ? MAYBE_DIRTY : CLEAN;
    set_signal_status(derived, status);
    if (!derived.equals(value)) {
      derived.v = value;
      derived.wv = increment_write_version();
    }
  }
  const old_values = /* @__PURE__ */ new Map();
  function source(v, stack) {
    var signal = {
      f: 0,
      // TODO ideally we could skip this altogether, but it causes type errors
      v,
      reactions: null,
      equals,
      rv: 0,
      wv: 0
    };
    return signal;
  }
  // @__NO_SIDE_EFFECTS__
  function state(v, stack) {
    const s = source(v);
    push_reaction_value(s);
    return s;
  }
  function set(source2, value, should_proxy = false) {
    if (active_reaction !== null && !untracking && is_runes() && (active_reaction.f & (DERIVED | BLOCK_EFFECT)) !== 0 && !reaction_sources?.includes(source2)) {
      state_unsafe_mutation();
    }
    let new_value = should_proxy ? proxy(value) : value;
    return internal_set(source2, new_value);
  }
  function internal_set(source2, value) {
    if (!source2.equals(value)) {
      var old_value = source2.v;
      if (is_destroying_effect) {
        old_values.set(source2, value);
      } else {
        old_values.set(source2, old_value);
      }
      source2.v = value;
      if ((source2.f & DERIVED) !== 0) {
        if ((source2.f & DIRTY) !== 0) {
          execute_derived(
            /** @type {Derived} */
            source2
          );
        }
        set_signal_status(source2, (source2.f & UNOWNED) === 0 ? CLEAN : MAYBE_DIRTY);
      }
      source2.wv = increment_write_version();
      mark_reactions(source2, DIRTY);
      if (active_effect !== null && (active_effect.f & CLEAN) !== 0 && (active_effect.f & (BRANCH_EFFECT | ROOT_EFFECT)) === 0) {
        if (untracked_writes === null) {
          set_untracked_writes([source2]);
        } else {
          untracked_writes.push(source2);
        }
      }
    }
    return value;
  }
  function mark_reactions(signal, status) {
    var reactions = signal.reactions;
    if (reactions === null) return;
    var length = reactions.length;
    for (var i = 0; i < length; i++) {
      var reaction = reactions[i];
      var flags = reaction.f;
      if ((flags & DIRTY) !== 0) continue;
      set_signal_status(reaction, status);
      if ((flags & (CLEAN | UNOWNED)) !== 0) {
        if ((flags & DERIVED) !== 0) {
          mark_reactions(
            /** @type {Derived} */
            reaction,
            MAYBE_DIRTY
          );
        } else {
          schedule_effect(
            /** @type {Effect} */
            reaction
          );
        }
      }
    }
  }
  var next_sibling_getter;
  // @__NO_SIDE_EFFECTS__
  function get_next_sibling$1(node) {
    return next_sibling_getter.call(node);
  }
  let is_throwing_error = false;
  let is_flushing = false;
  let last_scheduled_effect = null;
  let is_updating_effect = false;
  let is_destroying_effect = false;
  function set_is_destroying_effect(value) {
    is_destroying_effect = value;
  }
  let queued_root_effects = [];
  let dev_effect_stack = [];
  let active_reaction = null;
  let untracking = false;
  function set_active_reaction(reaction) {
    active_reaction = reaction;
  }
  let active_effect = null;
  function set_active_effect(effect) {
    active_effect = effect;
  }
  let reaction_sources = null;
  function push_reaction_value(value) {
    if (active_reaction !== null && active_reaction.f & EFFECT_IS_UPDATING) {
      if (reaction_sources === null) {
        reaction_sources = [value];
      } else {
        reaction_sources.push(value);
      }
    }
  }
  let new_deps = null;
  let skipped_deps = 0;
  let untracked_writes = null;
  function set_untracked_writes(value) {
    untracked_writes = value;
  }
  let write_version = 1;
  let read_version = 0;
  let skip_reaction = false;
  function increment_write_version() {
    return ++write_version;
  }
  function check_dirtiness(reaction) {
    var flags = reaction.f;
    if ((flags & DIRTY) !== 0) {
      return true;
    }
    if ((flags & MAYBE_DIRTY) !== 0) {
      var dependencies = reaction.deps;
      var is_unowned = (flags & UNOWNED) !== 0;
      if (dependencies !== null) {
        var i;
        var dependency;
        var is_disconnected = (flags & DISCONNECTED) !== 0;
        var is_unowned_connected = is_unowned && active_effect !== null && !skip_reaction;
        var length = dependencies.length;
        if (is_disconnected || is_unowned_connected) {
          var derived = (
            /** @type {Derived} */
            reaction
          );
          var parent = derived.parent;
          for (i = 0; i < length; i++) {
            dependency = dependencies[i];
            if (is_disconnected || !dependency?.reactions?.includes(derived)) {
              (dependency.reactions ??= []).push(derived);
            }
          }
          if (is_disconnected) {
            derived.f ^= DISCONNECTED;
          }
          if (is_unowned_connected && parent !== null && (parent.f & UNOWNED) === 0) {
            derived.f ^= UNOWNED;
          }
        }
        for (i = 0; i < length; i++) {
          dependency = dependencies[i];
          if (check_dirtiness(
            /** @type {Derived} */
            dependency
          )) {
            update_derived(
              /** @type {Derived} */
              dependency
            );
          }
          if (dependency.wv > reaction.wv) {
            return true;
          }
        }
      }
      if (!is_unowned || active_effect !== null && !skip_reaction) {
        set_signal_status(reaction, CLEAN);
      }
    }
    return false;
  }
  function propagate_error(error, effect) {
    var current = effect;
    while (current !== null) {
      if ((current.f & BOUNDARY_EFFECT) !== 0) {
        try {
          current.fn(error);
          return;
        } catch {
          current.f ^= BOUNDARY_EFFECT;
        }
      }
      current = current.parent;
    }
    is_throwing_error = false;
    throw error;
  }
  function should_rethrow_error(effect) {
    return (effect.f & DESTROYED) === 0 && (effect.parent === null || (effect.parent.f & BOUNDARY_EFFECT) === 0);
  }
  function handle_error(error, effect, previous_effect, component_context2) {
    if (is_throwing_error) {
      if (previous_effect === null) {
        is_throwing_error = false;
      }
      if (should_rethrow_error(effect)) {
        throw error;
      }
      return;
    }
    if (previous_effect !== null) {
      is_throwing_error = true;
    }
    propagate_error(error, effect);
    if (should_rethrow_error(effect)) {
      throw error;
    }
  }
  function schedule_possible_effect_self_invalidation(signal, effect, root2 = true) {
    var reactions = signal.reactions;
    if (reactions === null) return;
    for (var i = 0; i < reactions.length; i++) {
      var reaction = reactions[i];
      if (reaction_sources?.includes(signal)) continue;
      if ((reaction.f & DERIVED) !== 0) {
        schedule_possible_effect_self_invalidation(
          /** @type {Derived} */
          reaction,
          effect,
          false
        );
      } else if (effect === reaction) {
        if (root2) {
          set_signal_status(reaction, DIRTY);
        } else if ((reaction.f & CLEAN) !== 0) {
          set_signal_status(reaction, MAYBE_DIRTY);
        }
        schedule_effect(
          /** @type {Effect} */
          reaction
        );
      }
    }
  }
  function update_reaction(reaction) {
    var previous_deps = new_deps;
    var previous_skipped_deps = skipped_deps;
    var previous_untracked_writes = untracked_writes;
    var previous_reaction = active_reaction;
    var previous_skip_reaction = skip_reaction;
    var previous_reaction_sources = reaction_sources;
    var previous_component_context = component_context;
    var previous_untracking = untracking;
    var flags = reaction.f;
    new_deps = /** @type {null | Value[]} */
    null;
    skipped_deps = 0;
    untracked_writes = null;
    skip_reaction = (flags & UNOWNED) !== 0 && (untracking || !is_updating_effect || active_reaction === null);
    active_reaction = (flags & (BRANCH_EFFECT | ROOT_EFFECT)) === 0 ? reaction : null;
    reaction_sources = null;
    set_component_context(reaction.ctx);
    var cleanup_renderer = void 0;
    if ((reaction.f & DERIVED) === 0) {
      var effect = (
        /** @type {Effect} */
        reaction
      );
      if (effect.renderer) {
        cleanup_renderer = push_renderer(effect.renderer);
      }
    }
    untracking = false;
    read_version++;
    reaction.f |= EFFECT_IS_UPDATING;
    try {
      var result = (
        /** @type {Function} */
        (0, reaction.fn)()
      );
      var deps = reaction.deps;
      if (new_deps !== null) {
        var i;
        remove_reactions(reaction, skipped_deps);
        if (deps !== null && skipped_deps > 0) {
          deps.length = skipped_deps + new_deps.length;
          for (i = 0; i < new_deps.length; i++) {
            deps[skipped_deps + i] = new_deps[i];
          }
        } else {
          reaction.deps = deps = new_deps;
        }
        if (!skip_reaction) {
          for (i = skipped_deps; i < deps.length; i++) {
            (deps[i].reactions ??= []).push(reaction);
          }
        }
      } else if (deps !== null && skipped_deps < deps.length) {
        remove_reactions(reaction, skipped_deps);
        deps.length = skipped_deps;
      }
      if (is_runes() && untracked_writes !== null && !untracking && deps !== null && (reaction.f & (DERIVED | MAYBE_DIRTY | DIRTY)) === 0) {
        for (i = 0; i < /** @type {Source[]} */
        untracked_writes.length; i++) {
          schedule_possible_effect_self_invalidation(
            untracked_writes[i],
            /** @type {Effect} */
            reaction
          );
        }
      }
      if (previous_reaction !== null && previous_reaction !== reaction) {
        read_version++;
        if (untracked_writes !== null) {
          if (previous_untracked_writes === null) {
            previous_untracked_writes = untracked_writes;
          } else {
            previous_untracked_writes.push(.../** @type {Source[]} */
            untracked_writes);
          }
        }
      }
      return result;
    } finally {
      new_deps = previous_deps;
      skipped_deps = previous_skipped_deps;
      untracked_writes = previous_untracked_writes;
      active_reaction = previous_reaction;
      skip_reaction = previous_skip_reaction;
      reaction_sources = previous_reaction_sources;
      set_component_context(previous_component_context);
      cleanup_renderer?.();
      untracking = previous_untracking;
      reaction.f ^= EFFECT_IS_UPDATING;
    }
  }
  function remove_reaction(signal, dependency) {
    let reactions = dependency.reactions;
    if (reactions !== null) {
      var index = index_of.call(reactions, signal);
      if (index !== -1) {
        var new_length = reactions.length - 1;
        if (new_length === 0) {
          reactions = dependency.reactions = null;
        } else {
          reactions[index] = reactions[new_length];
          reactions.pop();
        }
      }
    }
    if (reactions === null && (dependency.f & DERIVED) !== 0 && // Destroying a child effect while updating a parent effect can cause a dependency to appear
    // to be unused, when in fact it is used by the currently-updating parent. Checking `new_deps`
    // allows us to skip the expensive work of disconnecting and immediately reconnecting it
    (new_deps === null || !new_deps.includes(dependency))) {
      set_signal_status(dependency, MAYBE_DIRTY);
      if ((dependency.f & (UNOWNED | DISCONNECTED)) === 0) {
        dependency.f ^= DISCONNECTED;
      }
      destroy_derived_effects(
        /** @type {Derived} **/
        dependency
      );
      remove_reactions(
        /** @type {Derived} **/
        dependency,
        0
      );
    }
  }
  function remove_reactions(signal, start_index) {
    var dependencies = signal.deps;
    if (dependencies === null) return;
    for (var i = start_index; i < dependencies.length; i++) {
      remove_reaction(signal, dependencies[i]);
    }
  }
  function update_effect(effect) {
    var flags = effect.f;
    if ((flags & DESTROYED) !== 0) {
      return;
    }
    set_signal_status(effect, CLEAN);
    var previous_effect = active_effect;
    var previous_component_context = component_context;
    var was_updating_effect = is_updating_effect;
    active_effect = effect;
    is_updating_effect = true;
    try {
      if ((flags & BLOCK_EFFECT) !== 0) {
        destroy_block_effect_children(effect);
      } else {
        destroy_effect_children(effect);
      }
      execute_effect_teardown(effect);
      var teardown = update_reaction(effect);
      effect.teardown = typeof teardown === "function" ? teardown : null;
      effect.wv = write_version;
      var deps = effect.deps;
      var dep;
      if (DEV && tracing_mode_flag && (effect.f & DIRTY) !== 0 && deps !== null) ;
      if (DEV) ;
    } catch (error) {
      handle_error(error, effect, previous_effect, previous_component_context || effect.ctx);
    } finally {
      is_updating_effect = was_updating_effect;
      active_effect = previous_effect;
    }
  }
  function infinite_loop_guard() {
    try {
      effect_update_depth_exceeded();
    } catch (error) {
      if (last_scheduled_effect !== null) {
        {
          handle_error(error, last_scheduled_effect, null);
        }
      } else {
        throw error;
      }
    }
  }
  function flush_queued_root_effects() {
    var was_updating_effect = is_updating_effect;
    try {
      var flush_count = 0;
      is_updating_effect = true;
      while (queued_root_effects.length > 0) {
        if (flush_count++ > 1e3) {
          infinite_loop_guard();
        }
        var root_effects = queued_root_effects;
        var length = root_effects.length;
        queued_root_effects = [];
        for (var i = 0; i < length; i++) {
          var collected_effects = process_effects(root_effects[i]);
          flush_queued_effects(collected_effects);
        }
        old_values.clear();
      }
    } finally {
      is_flushing = false;
      is_updating_effect = was_updating_effect;
      last_scheduled_effect = null;
    }
  }
  function flush_queued_effects(effects) {
    var length = effects.length;
    if (length === 0) return;
    for (var i = 0; i < length; i++) {
      var effect = effects[i];
      if ((effect.f & (DESTROYED | INERT)) === 0) {
        try {
          if (check_dirtiness(effect)) {
            update_effect(effect);
            if (effect.deps === null && effect.first === null && effect.nodes_start === null) {
              if (effect.teardown === null) {
                unlink_effect(effect);
              } else {
                effect.fn = null;
              }
            }
          }
        } catch (error) {
          handle_error(error, effect, null, effect.ctx);
        }
      }
    }
  }
  function schedule_effect(signal) {
    if (!is_flushing) {
      is_flushing = true;
      queueMicrotask(flush_queued_root_effects);
    }
    var effect = last_scheduled_effect = signal;
    while (effect.parent !== null) {
      effect = effect.parent;
      var flags = effect.f;
      if ((flags & (ROOT_EFFECT | BRANCH_EFFECT)) !== 0) {
        if ((flags & CLEAN) === 0) return;
        effect.f ^= CLEAN;
      }
    }
    queued_root_effects.push(effect);
  }
  function process_effects(root2) {
    var effects = [];
    var effect = root2;
    while (effect !== null) {
      var flags = effect.f;
      var is_branch = (flags & (BRANCH_EFFECT | ROOT_EFFECT)) !== 0;
      var is_skippable_branch = is_branch && (flags & CLEAN) !== 0;
      if (!is_skippable_branch && (flags & INERT) === 0) {
        if ((flags & EFFECT) !== 0) {
          effects.push(effect);
        } else if (is_branch) {
          effect.f ^= CLEAN;
        } else {
          try {
            if (check_dirtiness(effect)) {
              update_effect(effect);
            }
          } catch (error) {
            handle_error(error, effect, null, effect.ctx);
          }
        }
        var child = effect.first;
        if (child !== null) {
          effect = child;
          continue;
        }
      }
      var parent = effect.parent;
      effect = effect.next;
      while (effect === null && parent !== null) {
        effect = parent.next;
        parent = parent.parent;
      }
    }
    return effects;
  }
  function get(signal) {
    var flags = signal.f;
    var is_derived = (flags & DERIVED) !== 0;
    if (active_reaction !== null && !untracking) {
      if (!reaction_sources?.includes(signal)) {
        var deps = active_reaction.deps;
        if (signal.rv < read_version) {
          signal.rv = read_version;
          if (new_deps === null && deps !== null && deps[skipped_deps] === signal) {
            skipped_deps++;
          } else if (new_deps === null) {
            new_deps = [signal];
          } else if (!skip_reaction || !new_deps.includes(signal)) {
            new_deps.push(signal);
          }
        }
      }
    } else if (is_derived && /** @type {Derived} */
    signal.deps === null && /** @type {Derived} */
    signal.effects === null) {
      var derived = (
        /** @type {Derived} */
        signal
      );
      var parent = derived.parent;
      if (parent !== null && (parent.f & UNOWNED) === 0) {
        derived.f ^= UNOWNED;
      }
    }
    if (is_derived) {
      derived = /** @type {Derived} */
      signal;
      if (check_dirtiness(derived)) {
        update_derived(derived);
      }
    }
    if (is_destroying_effect && old_values.has(signal)) {
      return old_values.get(signal);
    }
    return signal.v;
  }
  const STATUS_MASK = -7169;
  function set_signal_status(signal, status) {
    signal.f = signal.f & STATUS_MASK | status;
  }
  function push_effect(effect, parent_effect) {
    var parent_last = parent_effect.last;
    if (parent_last === null) {
      parent_effect.last = parent_effect.first = effect;
    } else {
      parent_last.next = effect;
      effect.prev = parent_last;
      parent_effect.last = effect;
    }
  }
  function create_effect(type, fn, sync, push = true) {
    var parent = active_effect;
    var effect = {
      ctx: component_context,
      deps: null,
      nodes_start: null,
      nodes_end: null,
      f: type | DIRTY,
      first: null,
      // we only need to update the renderer for render effects
      renderer: (type & RENDER_EFFECT) !== 0 ? get_renderer() : void 0,
      fn,
      last: null,
      next: null,
      parent,
      prev: null,
      teardown: null,
      transitions: null,
      wv: 0
    };
    {
      try {
        update_effect(effect);
        effect.f |= EFFECT_RAN;
      } catch (e) {
        destroy_effect(effect);
        throw e;
      }
    }
    var inert = effect.deps === null && effect.first === null && effect.nodes_start === null && effect.teardown === null && (effect.f & (EFFECT_HAS_DERIVED | BOUNDARY_EFFECT)) === 0;
    if (!inert && push) {
      if (parent !== null) {
        push_effect(effect, parent);
      }
      if (active_reaction !== null && (active_reaction.f & DERIVED) !== 0) {
        var derived = (
          /** @type {Derived} */
          active_reaction
        );
        (derived.effects ??= []).push(effect);
      }
    }
    return effect;
  }
  function effect_root(fn) {
    const effect = create_effect(ROOT_EFFECT, fn);
    return () => {
      destroy_effect(effect);
    };
  }
  function block(fn, flags = 0) {
    return create_effect(RENDER_EFFECT | BLOCK_EFFECT | flags, fn);
  }
  function branch(fn, push = true) {
    return create_effect(RENDER_EFFECT | BRANCH_EFFECT, fn, true, push);
  }
  function execute_effect_teardown(effect) {
    var teardown = effect.teardown;
    if (teardown !== null) {
      const previously_destroying_effect = is_destroying_effect;
      const previous_reaction = active_reaction;
      set_is_destroying_effect(true);
      set_active_reaction(null);
      try {
        teardown.call(null);
      } finally {
        set_is_destroying_effect(previously_destroying_effect);
        set_active_reaction(previous_reaction);
      }
    }
  }
  function destroy_effect_children(signal, remove_dom = false) {
    var effect = signal.first;
    signal.first = signal.last = null;
    while (effect !== null) {
      var next = effect.next;
      if ((effect.f & ROOT_EFFECT) !== 0) {
        effect.parent = null;
      } else {
        destroy_effect(effect, remove_dom);
      }
      effect = next;
    }
  }
  function destroy_block_effect_children(signal) {
    var effect = signal.first;
    while (effect !== null) {
      var next = effect.next;
      if ((effect.f & BRANCH_EFFECT) === 0) {
        destroy_effect(effect);
      }
      effect = next;
    }
  }
  function destroy_effect(effect, remove_dom = true) {
    var removed = false;
    if ((remove_dom || (effect.f & HEAD_EFFECT) !== 0) && effect.nodes_start !== null) {
      remove_effect_dom(
        effect.nodes_start,
        /** @type {TemplateNode} */
        effect.nodes_end,
        effect.renderer
      );
      removed = true;
    }
    destroy_effect_children(effect, remove_dom && !removed);
    remove_reactions(effect, 0);
    set_signal_status(effect, DESTROYED);
    var transitions = effect.transitions;
    if (transitions !== null) {
      for (const transition of transitions) {
        transition.stop();
      }
    }
    execute_effect_teardown(effect);
    var parent = effect.parent;
    if (parent !== null && parent.first !== null) {
      unlink_effect(effect);
    }
    effect.next = effect.prev = effect.teardown = effect.ctx = effect.deps = effect.fn = effect.nodes_start = effect.nodes_end = null;
  }
  function remove_effect_dom(node, end, renderer2) {
    while (node !== null) {
      var next = node === end ? null : (
        /** @type {TemplateNode} */
        (renderer2.getNextSibling ?? get_next_sibling$1)(node)
      );
      if (renderer2) {
        renderer2.remove(node);
      } else {
        node.remove();
      }
      node = next;
    }
  }
  function unlink_effect(effect) {
    var parent = effect.parent;
    var prev = effect.prev;
    var next = effect.next;
    if (prev !== null) prev.next = next;
    if (next !== null) next.prev = prev;
    if (parent !== null) {
      if (parent.first === effect) parent.first = next;
      if (parent.last === effect) parent.last = prev;
    }
  }
  function pause_effect(effect, callback) {
    var transitions = [];
    pause_children(effect, transitions, true);
    run_out_transitions(transitions, () => {
      destroy_effect(effect);
    });
  }
  function run_out_transitions(transitions, fn) {
    var remaining = transitions.length;
    if (remaining > 0) {
      var check = () => --remaining || fn();
      for (var transition of transitions) {
        transition.out(check);
      }
    } else {
      fn();
    }
  }
  function pause_children(effect, transitions, local) {
    if ((effect.f & INERT) !== 0) return;
    effect.f ^= INERT;
    if (effect.transitions !== null) {
      for (const transition of effect.transitions) {
        if (transition.is_global || local) {
          transitions.push(transition);
        }
      }
    }
    var child = effect.first;
    while (child !== null) {
      var sibling2 = child.next;
      var transparent = (child.f & EFFECT_TRANSPARENT) !== 0 || (child.f & BRANCH_EFFECT) !== 0;
      pause_children(child, transitions, transparent ? local : false);
      child = sibling2;
    }
  }
  function key_block(node, get_key, render_fn) {
    var anchor = node;
    var key = UNINITIALIZED;
    var effect;
    var changed = not_equal;
    block(() => {
      if (changed(key, key = get_key())) {
        if (effect) {
          pause_effect(effect);
        }
        effect = branch(() => render_fn(anchor));
      }
    });
  }
  function create_text(value = "") {
    return get_renderer()?.createTextNode(value);
  }
  // @__NO_SIDE_EFFECTS__
  function get_first_child(node) {
    return get_renderer()?.getFirstChild(node);
  }
  // @__NO_SIDE_EFFECTS__
  function get_next_sibling(node) {
    return get_renderer()?.getNextSibling(node);
  }
  function sibling(node, count = 1, is_text = false) {
    let next_sibling = node;
    while (count--) {
      next_sibling = /** @type {TemplateNode} */
      /* @__PURE__ */ get_next_sibling(next_sibling);
    }
    return next_sibling;
  }
  function create_element(tag, _namespace, is) {
    let options = is ? { is } : void 0;
    return get_renderer()?.createElement(tag, options);
  }
  function create_fragment() {
    return get_renderer()?.createFragment();
  }
  function create_comment(data = "") {
    return get_renderer()?.createComment(data);
  }
  function set_attribute(element, key, value = "") {
    return get_renderer()?.setAttribute(element, key, value);
  }
  function assign_nodes(start, end) {
    var effect = (
      /** @type {Effect} */
      active_effect
    );
    if (effect.nodes_start === null) {
      effect.nodes_start = start;
      effect.nodes_end = end;
    }
  }
  function structure_to_fragment(structure, ns, namespace_stack = [], foreign_object_count = 0) {
    var fragment = create_fragment();
    for (var i = 0; i < structure.length; i += 1) {
      var item = structure[i];
      if (item == null || Array.isArray(item)) {
        const data = item ? item[0] : "";
        append(null, create_comment(data), fragment);
      } else if (typeof item === "string") {
        append(null, create_text(item), fragment);
        continue;
      } else {
        let namespace = foreign_object_count > 0 ? void 0 : namespace_stack[namespace_stack.length - 1] ?? (item.e === "svg" ? NAMESPACE_SVG : item.e === "math" ? NAMESPACE_MATHML : void 0);
        if (namespace !== namespace_stack[namespace_stack.length - 1]) {
          namespace_stack.push(namespace);
        }
        var element = create_element(item.e, namespace, item.is);
        for (var key in item.p) {
          set_attribute(element, key, item.p[key]);
        }
        if (item.c) {
          const elem_fragment = structure_to_fragment(
            item.c,
            ns,
            namespace_stack,
            element.tagName === "foreignObject" ? foreign_object_count + 1 : foreign_object_count
          );
          append(null, elem_fragment, element);
        }
        namespace_stack.pop();
        append(null, element, fragment);
      }
    }
    return fragment;
  }
  // @__NO_SIDE_EFFECTS__
  function template_fn(structure, flags) {
    var node;
    return () => {
      node = structure_to_fragment(structure);
      node = /** @type {Node} */
      /* @__PURE__ */ get_first_child(node);
      {
        assign_nodes(node, node);
      }
      return node;
    };
  }
  function append(anchor, dom, parent) {
    const renderer2 = get_renderer();
    if (parent == null) {
      parent = renderer2?.getParent(anchor);
    }
    renderer2?.insert(parent, dom, anchor);
  }
  let renderer$1 = null;
  function get_renderer() {
    return renderer$1;
  }
  function push_renderer($renderer) {
    let old_renderer = renderer$1;
    renderer$1 = $renderer;
    return () => {
      renderer$1 = old_renderer;
    };
  }
  function event(name, element, handler) {
    renderer$1?.addEventListener(element, name, handler);
  }
  function createCustomRenderer(renderer2) {
    return {
      ...renderer2,
      /**
       * @param {*} Component
       * @param {*} options
       */
      render(Component, { target, props }) {
        var cleanup = push_renderer(renderer2);
        effect_root(() => {
          var anchor = renderer2.createComment("");
          renderer2.insert(target, anchor, null);
          branch(() => {
            Component(anchor, props);
          });
        });
        cleanup();
      }
    };
  }
  let pageId;
  const event_reg_xp = /^(bind|catch|capture-bind|capture-catch|global-bind)([A-Za-z]+)$/;
  const event_type_map = {
    bind: "bindEvent",
    catch: "catchEvent",
    "capture-bind": "capture-bind",
    "capture-catch": "capture-catch",
    "global-bind": "global-bindEvent"
  };
  const parents = /* @__PURE__ */ new WeakMap();
  function set_page_id(id) {
    pageId = id;
  }
  const create_element_map = /* @__PURE__ */ new Map([
    [
      "view",
      (...view) => {
        const el = {
          kind: "view",
          tagName: "view",
          children: [],
          attributes: {}
        };
        console.log(
          "[view]",
          JSON.stringify(view),
          JSON.stringify(el)
        );
        return el;
      }
    ],
    [
      "scroll-view",
      (...scrollView) => {
        const el = {
          kind: "scroll-view",
          tagName: "scroll-view",
          children: [],
          attributes: {}
        };
        console.log(
          "[scrollView]",
          JSON.stringify(scrollView),
          JSON.stringify(el)
        );
        return el;
      }
    ],
    [
      "text",
      (...text) => {
        const el = {
          kind: "text",
          tagName: "text",
          children: [],
          attributes: {}
        };
        console.log(
          "[text]",
          JSON.stringify(text),
          JSON.stringify(el)
        );
        return el;
      }
    ],
    [
      "list",
      (...list) => {
        const el = {
          kind: "list",
          tagName: "list",
          children: [],
          attributes: {}
        };
        console.log(
          "[list]",
          JSON.stringify(list),
          JSON.stringify(el)
        );
        return el;
      }
    ],
    [
      "image",
      (...image) => {
        const el = {
          kind: "image",
          tagName: "image",
          children: [],
          attributes: {}
        };
        console.log(
          "[image]",
          JSON.stringify(image),
          JSON.stringify(el)
        );
        return el;
      }
    ]
  ]);
  const __CreateElement = (...p) => {
    const el = {
      kind: p[0] || "element",
      tagName: p[0] || "element",
      children: [],
      attributes: {}
    };
    console.log("[__CreateElement]", JSON.stringify(p), JSON.stringify(el));
    return el;
  };
  const __CreateRawText = (data) => {
    const node = {
      kind: "text",
      tagName: "text",
      children: [],
      attributes: {},
      data
    };
    console.log("[__CreateRawText]", data, JSON.stringify(node));
    return node;
  };
  const __SetAttribute = (node, key, value) => {
    console.log(
      "[__SetAttribute]",
      JSON.stringify(node),
      key,
      JSON.stringify(value)
    );
    if (node) node.attributes[key] = value;
  };
  const __FlushElementTree = (node) => {
    console.log("[__FlushElementTree]", JSON.stringify(node));
  };
  const __CreateNonElement = (pageId2) => {
    const el = {
      kind: "comment",
      tagName: "comment",
      children: [],
      attributes: {}
    };
    console.log("[__CreateNonElement]", pageId2, JSON.stringify(el));
    return el;
  };
  const __FirstElement = (element) => {
    const first = element?.children?.[0] || null;
    console.log(
      "[__FirstElement]",
      JSON.stringify(element),
      "->",
      JSON.stringify(first)
    );
    return first;
  };
  const __NextElement = (element) => {
    const parent = parents.get(element);
    if (!parent || !parent.children) {
      console.log(
        "[__NextElement]",
        JSON.stringify(element),
        "-> null (no parent)"
      );
      return null;
    }
    const idx = parent.children.indexOf(element);
    const next = parent.children[idx + 1] || null;
    console.log(
      "[__NextElement]",
      JSON.stringify(element),
      "->",
      JSON.stringify(next)
    );
    return next;
  };
  const __InsertElementBefore = (parent, child, anchor) => {
    console.log(
      "[__InsertElementBefore] parent:",
      JSON.stringify(parent),
      "child:",
      JSON.stringify(child),
      "anchor:",
      JSON.stringify(anchor)
    );
    if (!parent.children) parent.children = [];
    if (anchor) {
      const idx = parent.children.indexOf(anchor);
      if (idx !== -1) {
        parent.children.splice(idx, 0, child);
        return;
      }
    }
    parent.children.push(child);
  };
  const __RemoveElement = (parent, node) => {
    console.log(
      "[__RemoveElement] parent:",
      JSON.stringify(parent),
      "node:",
      JSON.stringify(node)
    );
    if (parent.children) {
      parent.children = parent.children.filter((el) => el !== node);
    }
  };
  const __GetParent = (element) => {
    const parent = parents.get(element) || null;
    console.log(
      "[__GetParent]",
      JSON.stringify(element),
      "->",
      JSON.stringify(parent)
    );
    return parent;
  };
  const __AddEvent = (element, event2, name, handler) => {
    console.log(
      "[__AddEvent]",
      JSON.stringify(element),
      event2,
      name,
      typeof handler
    );
    if (typeof handler === "function") {
      element.attributes["__handler"] = handler;
      console.log("[__AddEvent] Stored function");
    } else if (handler && typeof handler === "object") {
      console.log(
        "[__AddEvent] Handler object keys:",
        Object.keys(handler)
      );
    }
  };
  const renderer = createCustomRenderer({
    createFragment() {
      return {
        kind: "fragment",
        children: []
      };
    },
    setAttribute(element, key, value) {
      console.log(
        "[setAttribute]",
        JSON.stringify(element),
        key,
        JSON.stringify(value)
      );
      if (element) element.attributes[key] = value;
    },
    createElement(name) {
      const args = [pageId];
      if (!create_element_map.has(name)) {
        args.unshift(name);
      }
      if (name === "list") {
        args.push(
          (...args2) => console.log("component at index", args2)
        );
        args.push(
          (...args2) => console.log("enqueue component", args2)
        );
      }
      const element = (create_element_map.get(name) ?? __CreateElement)(...args);
      return element;
    },
    createTextNode(data) {
      return __CreateRawText(data);
    },
    setText(node, text) {
      __SetAttribute(node, "text", text);
      __FlushElementTree(node);
    },
    createComment() {
      return __CreateNonElement(pageId);
    },
    getFirstChild(element) {
      if (element.kind === "fragment") {
        return element.children?.[0];
      }
      return __FirstElement(element) || void 0;
    },
    getNextSibling(element) {
      const parent = parents.get(element);
      if (parent && "kind" in parent && parent.kind === "fragment") {
        const idx = parent.children?.findIndex(
          (el) => el === element
        );
        return parent.children?.[idx + 1];
      }
      const sibling2 = __NextElement(element);
      return sibling2 || void 0;
    },
    insert(parent, element, anchor) {
      if (parent?.kind === "fragment") {
        if (parent.children == null) {
          parent.children = [];
        }
        if (element.kind === "fragment") {
          for (let child of element.children || []) {
            const idx = parent.children.findIndex(
              (el) => el === anchor
            );
            parent.children.splice(
              idx !== -1 ? idx : parent.children.length,
              0,
              child
            );
            parents.set(child, parent);
          }
        } else {
          const idx = parent.children.findIndex(
            (el) => el === anchor
          );
          parent.children.splice(
            idx !== -1 ? idx : parent.children.length,
            0,
            element
          );
          parents.set(element, parent);
        }
      } else {
        const children = element.children ?? [
          element
        ];
        for (let child of children) {
          __InsertElementBefore(
            parent,
            child,
            anchor
          );
          parents.set(child, parent);
        }
        __FlushElementTree(parent);
      }
    },
    remove(node) {
      if (!node) return;
      const parent = parents.get(node);
      if (!parent) return;
      if (parent.kind === "fragment") {
        parent.children = parent.children?.filter(
          (el) => el !== node
        );
      } else {
        __RemoveElement(parent, node);
        __FlushElementTree(parent);
      }
    },
    getParent(element) {
      return parents.get(element) ?? __GetParent(element) ?? void 0;
    },
    cloneNode(node) {
      return { ...node, children: [...node.children] };
    },
    addEventListener(element, event_name, handler) {
      let match = event_name.match(event_reg_xp);
      if (!match) return;
      const event2 = event_type_map[match[1]];
      const name = match[2];
      console.log("[addEventListener]", event2, name, typeof handler);
      __AddEvent(element, event2, name, handler);
      if (typeof globalThis.__AddEvent === "function") {
        globalThis.__AddEvent(element, event2, name, handler);
      }
    }
  });
  var root_1 = /* @__PURE__ */ template_fn([
    {
      e: "image",
      p: {
        src: "https://github.com/sveltejs/branding/blob/master/svelte-logo-square.png?raw=true"
      }
    }
  ]);
  var root = /* @__PURE__ */ template_fn([
    {
      e: "view",
      p: { class: "main" },
      c: [
        ,
        {
          e: "view",
          p: { class: "add" },
          c: [
            {
              e: "text",
              p: { class: "title" },
              c: ["Svelte + Hermes Todo"]
            },
            {
              e: "view",
              p: { class: "input" },
              c: [
                { e: "input" },
                {
                  e: "view",
                  p: { class: "button" },
                  c: [{ e: "text", c: ["Add Todo 123"] }]
                }
              ]
            }
          ]
        }
      ]
    }
  ]);
  function Test($$anchor) {
    var $$pop_renderer = push_renderer(renderer);
    let todo = /* @__PURE__ */ state("");
    let todos = proxy([]);
    var view = root();
    var node = /* @__PURE__ */ get_first_child(view);
    key_block(node, () => todos.length, ($$anchor2) => {
      var image = root_1();
      append($$anchor2, image);
    });
    var view_1 = sibling(node);
    var view_2 = sibling(/* @__PURE__ */ get_first_child(view_1));
    var input = /* @__PURE__ */ get_first_child(view_2);
    var view_3 = sibling(input);
    event("bindinput", input, (e) => {
      set(todo, e.detail.value, true);
    });
    event("bindtap", view_3, () => {
      console.log("pressed");
      if (get(todo)) {
        todos.push({ todo: get(todo), done: false });
      }
    });
    append($$anchor, view);
    $$pop_renderer();
  }
  if (typeof console === "undefined") {
    globalThis.console = {
      log: (...args) => print(...args),
      warn: (...args) => print(...args),
      error: (...args) => print(...args)
    };
  }
  if (typeof __CreatePage === "undefined") {
    globalThis.__CreatePage = (id, index) => {
      console.log("[__CreatePage]", id, index);
      return { id, index, kind: "page" };
    };
  }
  if (typeof __GetElementUniqueID === "undefined") {
    globalThis.__GetElementUniqueID = (page) => {
      console.log("[__GetElementUniqueID]", page);
      return page.id || "page-0";
    };
  }
  globalThis.queueMicrotask = function(callback) {
    Promise.resolve().then(callback);
  };
  globalThis.renderPage = function() {
    let page = __CreatePage("0", 0);
    let pageId2 = __GetElementUniqueID(page);
    set_page_id(pageId2);
    const fragment = renderer.createFragment();
    renderer.render(Test, { target: fragment });
    renderer.insert(page, fragment, null);
  };
  globalThis.updatePage = function() {
  };
  globalThis.processData = function() {
  };
  globalThis.runWorklet = function(value, params) {
    if (typeof value === "function") {
      value(...params);
    }
  };
  renderPage();
})();
