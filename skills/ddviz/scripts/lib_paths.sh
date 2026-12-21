# Bundles contain viz/hooks with rendered filenames. Source-tree tests use
# shared-viz/hooks, where templated libraries still have the template. prefix.
LIB_DIR="${BASH_SOURCE[0]%/*}/../../../viz/hooks"
TEMPLATE_PREFIX=''
if [[ ! -f "$LIB_DIR/ddviz_json.sh" ]]; then
  LIB_DIR="${BASH_SOURCE[0]%/*}/../../../../../../shared-viz/hooks"
  TEMPLATE_PREFIX='template.'
fi
