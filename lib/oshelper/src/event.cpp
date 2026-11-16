#include <event.hpp>
#include <mutex.hpp>
#include <xcontainer.hpp>
#include <timeout.hpp>
#include <xatomic.hpp>
#include <xabstractthread.hpp>
#include <xscopeguard.hpp>
#include <criticalarea.hpp>

#if defined(FREERTOS) || defined(USE_FREERTOS)

namespace {

    struct ElapsedTimerLess {
        constexpr bool operator()(ElapsedTimer const & lhs,ElapsedTimer const & rhs) const noexcept
        { return lhs.remaining() < rhs.remaining(); }
    };

    class EventDispatcher final {
        Mutex mutable m_events_mtx_{};
        XDeque<event_fn> m_events_{};
        XMultimap<ElapsedTimer,event_fn,ElapsedTimerLess> m_delayEvents_{};
        XAtomicInt m_ref_{};
        void * m_ownershipThread_ { xTaskGetCurrentTaskHandle() };

        struct RefGuard final {
            X_IMPLICIT RefGuard(auto const obj) noexcept :m_obj_{obj} { obj->ref();}
            ~RefGuard() noexcept { m_obj_->deref(); }
        private:
            EventDispatcher * m_obj_{};
        };

    public:
        explicit EventDispatcher() = default;
        ~EventDispatcher() = default;

        constexpr void * ownershipThread() const noexcept
        { return m_ownershipThread_; }

        void ref() noexcept
        { m_ref_.ref(); }

        void deref() noexcept {
            if (!m_ref_.deref())
            { XUniquePtr<EventDispatcher>{this}; }
        }

        void sendEvent(event_fn fn) noexcept {
            RefGuard const g {this};
            std::unique_lock lk {m_events_mtx_};
            m_events_.push_front(std::move(fn));
        }

        void postEvent(event_fn fn) noexcept {
            RefGuard const g {this};
            std::unique_lock lk {m_events_mtx_};
            m_events_.push_back(std::move(fn));
        }

        void postTimeEvent(event_fn fn,uint32_t ms) noexcept {
            RefGuard const g {this};
            std::unique_lock lk {m_events_mtx_};
            m_delayEvents_.emplace(ms,std::move(fn));
        }

        void postTimeEvent(event_fn fn,std::chrono::milliseconds ms) noexcept {
            RefGuard const g {this};
            std::unique_lock lk {m_events_mtx_};
            m_delayEvents_.emplace(ms,std::move(fn));
        }

        void processEvent() noexcept {
            {
                RefGuard const g {this};
                processTimeEvent();
                processEventImpl();
            }
            XAbstractThread::yield();
        }

    private:
        void processTimeEvent() noexcept {
            std::unique_lock lk {m_events_mtx_};
            for (auto it { m_delayEvents_.begin() };it != m_delayEvents_.end();) {
                auto && evt { *it };
                auto && [t,e] { evt };
                if (!t) { ++it; continue; }
                m_events_.push_back(std::move(e));
                it = m_delayEvents_.erase(it);
            }
        }

        void processEventImpl() noexcept {
            for (auto const get {
                [this]() noexcept-> event_fn {
                    std::unique_lock lk{m_events_mtx_};
                    if (m_events_.empty()) { return {}; }
                    auto ret {std::move(m_events_.front()) };
                    m_events_.pop_front();
                    return ret;
                }
            };auto event{ get() };)
            { event(); }
        }
    };

    class EventDispatcherTls final {

        static void setCurrent(void * const v) noexcept
        { vTaskSetThreadLocalStoragePointer({},{},v); }

    public:
        static auto getCurrent() noexcept
        { return static_cast<EventDispatcher*>(pvTaskGetThreadLocalStoragePointer({},{})); }

        static EventDispatcher * current() noexcept {
            TaskCriticalArea t{};
            auto h{ getCurrent() };
            if (!h) {
                h = makeUnique<EventDispatcher>().release();
                if (h) { setCurrent(h); }
            }
            return h;
        }

        static void erase(EventDispatcher * const ev) noexcept {
            TaskCriticalArea t{};
            if (!ev || ev->ownershipThread() != xTaskGetCurrentTaskHandle() || ev != getCurrent() ) { return; }
            setCurrent({});
            ev->deref();
        }
    };

}

class EventLoopPrivate final {

public:
    EventLoop * q_ptr{};
    EventDispatcher * m_eventDispatcher{};
    XAtomicInt m_exit{};
    bool m_inExec{};

    W_DECLARE_PUBLIC(EventLoop)
    EventLoopPrivate() = default;
    ~EventLoopPrivate() = default;
};

EventLoop::EventLoop()
    :m_d_ptr_{ makeUnique<EventLoopPrivate>() }
{
    configASSERT(m_d_ptr_);
    m_d_ptr_->q_ptr = this;
    W_D(EventLoop);
    auto const evt{ EventDispatcherTls::current() };
    configASSERT(evt);
    evt->ref();
    d->m_eventDispatcher = evt;
}

EventLoop::~EventLoop()
{ EventDispatcherTls::erase(d_func()->m_eventDispatcher); }

void EventLoop::exec() noexcept {
    W_D(EventLoop);

    if (d->m_inExec) { return; }

    configASSERT(xTaskGetCurrentTaskHandle() == d->m_eventDispatcher->ownershipThread());

    XScopeGuard const guard {
        [d]()noexcept{ d->m_inExec = true; d->m_exit.storeRelease({}); },
        [d]()noexcept{ d->m_inExec = {}; }
    };

    while (!d->m_exit.loadAcquire())
    { d->m_eventDispatcher->processEvent(); }
}

void EventLoop::quit() noexcept
{ d_func()->m_exit.storeRelease(true); }

#define sendORPostEvent(x) do {             \
    auto const current{ el ?                    \
        el->m_d_ptr_->m_eventDispatcher :       \
        EventDispatcherTls::getCurrent() };     \
    if (!current) { return {}; }                \
    current->x;                                 \
    return true;                                \
} while (false)

bool EventLoop::sendEvent(event_fn fn,EventLoop * const el) noexcept
{ sendORPostEvent(sendEvent(std::move(fn))); }

bool EventLoop::postEvent(event_fn fn,EventLoop * const el) noexcept
{ sendORPostEvent(postEvent(std::move(fn))); }

bool EventLoop::postTimeEvent(uint32_t const ms,event_fn fn ,EventLoop * const el) noexcept
{ sendORPostEvent(postTimeEvent(std::move(fn),ms)); }

bool EventLoop::postTimeEvent(std::chrono::milliseconds const ms,event_fn fn,EventLoop * const el) noexcept
{ sendORPostEvent(postTimeEvent(std::move(fn),ms)); }

#endif
