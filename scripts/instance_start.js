(function (root) {
  'use strict';
  function instanceMode(instance) {
    if (instance.test_mode && instance.is_flow_test) throw new Error('副本模式衝突，請聯絡 GM。');
    return instance.test_mode ? 'developer' : instance.is_flow_test ? 'flow' : 'standard';
  }
  async function startInstanceRuntime(db, instance) {
    instanceMode(instance);
    if (!instance.scenario_entry_id) throw new Error('副本尚未綁定劇本，無法初始化 Runtime。');
    const { data, error } = await db.rpc('start_instance_with_runtime', { p_instance_id: instance.id });
    if (error) throw error;
    if (data?.status !== 'active' || typeof data.current_scene_key !== 'string' ||
        !data.current_scene_key.trim() || !data.scenario_version_id) {
      throw new Error('無法確認 Runtime 啟動結果。請重新查詢或安全重試。');
    }
    return data;
  }
  root.irInstanceStart = { instanceMode, startInstanceRuntime };
  if (typeof module !== 'undefined' && module.exports) module.exports = root.irInstanceStart;
})(globalThis);
