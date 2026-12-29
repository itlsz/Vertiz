#include "link_drop.h"

#include <utility>

namespace {

FORMATETC TextFormat() {
  return {CF_UNICODETEXT, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
}

}  // namespace

LinkDrop::LinkDrop(OnText on_text) : on_text_(std::move(on_text)) {}

HRESULT LinkDrop::QueryInterface(REFIID id, void** object) {
  if (id == IID_IUnknown || id == IID_IDropTarget) {
    *object = static_cast<IDropTarget*>(this);
    AddRef();
    return S_OK;
  }
  *object = nullptr;
  return E_NOINTERFACE;
}

ULONG LinkDrop::AddRef() { return ++references_; }

ULONG LinkDrop::Release() {
  ULONG left = --references_;
  if (left == 0) {
    delete this;
  }
  return left;
}

DWORD LinkDrop::Effect(DWORD allowed) const {
  if (!has_text_) {
    return DROPEFFECT_NONE;
  }
  // Algunos navegadores solo dejan enlazar, no copiar.
  return allowed & DROPEFFECT_COPY ? DROPEFFECT_COPY
                                   : allowed & DROPEFFECT_LINK;
}

HRESULT LinkDrop::DragEnter(IDataObject* data, DWORD, POINTL, DWORD* effect) {
  FORMATETC format = TextFormat();
  has_text_ = data->QueryGetData(&format) == S_OK;
  *effect = Effect(*effect);
  return S_OK;
}

HRESULT LinkDrop::DragOver(DWORD, POINTL, DWORD* effect) {
  *effect = Effect(*effect);
  return S_OK;
}

HRESULT LinkDrop::DragLeave() {
  has_text_ = false;
  return S_OK;
}

HRESULT LinkDrop::Drop(IDataObject* data, DWORD, POINTL, DWORD* effect) {
  *effect = Effect(*effect);
  has_text_ = false;
  FORMATETC format = TextFormat();
  STGMEDIUM medium = {};
  if (*effect == DROPEFFECT_NONE || FAILED(data->GetData(&format, &medium))) {
    return S_OK;
  }
  if (auto text = static_cast<const wchar_t*>(::GlobalLock(medium.hGlobal))) {
    std::wstring copy(text);
    ::GlobalUnlock(medium.hGlobal);
    on_text_(copy);
  }
  ::ReleaseStgMedium(&medium);
  return S_OK;
}
