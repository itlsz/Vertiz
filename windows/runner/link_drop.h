#ifndef RUNNER_LINK_DROP_H_
#define RUNNER_LINK_DROP_H_

#include <ole2.h>

#include <functional>
#include <string>

// Recibe el texto o el enlace que se suelta sobre la ventana.
class LinkDrop : public IDropTarget {
 public:
  using OnText = std::function<void(const std::wstring&)>;

  explicit LinkDrop(OnText on_text);
  virtual ~LinkDrop() = default;

  // IUnknown:
  HRESULT STDMETHODCALLTYPE QueryInterface(REFIID id, void** object) override;
  ULONG STDMETHODCALLTYPE AddRef() override;
  ULONG STDMETHODCALLTYPE Release() override;

  // IDropTarget:
  HRESULT STDMETHODCALLTYPE DragEnter(IDataObject* data, DWORD keys,
                                      POINTL point, DWORD* effect) override;
  HRESULT STDMETHODCALLTYPE DragOver(DWORD keys, POINTL point,
                                     DWORD* effect) override;
  HRESULT STDMETHODCALLTYPE DragLeave() override;
  HRESULT STDMETHODCALLTYPE Drop(IDataObject* data, DWORD keys, POINTL point,
                                 DWORD* effect) override;

 private:
  // Copiar, si lo que se arrastra es texto y quien lo trae lo permite.
  DWORD Effect(DWORD allowed) const;

  OnText on_text_;
  ULONG references_ = 1;
  bool has_text_ = false;
};

#endif  // RUNNER_LINK_DROP_H_
